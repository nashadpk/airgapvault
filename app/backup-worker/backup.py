import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

import boto3
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def run_pg_dump(output_sql: Path) -> None:
    env = os.environ.copy()
    env["PGPASSWORD"] = os.environ["PGPASSWORD"]
    cmd = [
        "pg_dump",
        "--host", os.environ["PGHOST"],
        "--port", os.environ.get("PGPORT", "5432"),
        "--username", os.environ["PGUSER"],
        "--dbname", os.environ["PGDATABASE"],
        "--no-owner",
        "--no-privileges",
        "--format=plain",
        "--file", str(output_sql),
    ]
    subprocess.run(cmd, env=env, check=True)


def encrypt_with_age(input_file: Path, output_file: Path, public_key: str) -> None:
    cmd = ["age", "--recipient", public_key.strip(), "--output", str(output_file), str(input_file)]
    subprocess.run(cmd, check=True)


def upload_to_s3(bucket: str, prefix: str, enc_path: Path, manifest_path: Path, metadata: dict[str, str]) -> None:
    s3 = boto3.client("s3", region_name=os.environ.get("AWS_REGION", "ap-south-1"))
    enc_key = f"{prefix}{enc_path.name}"
    man_key = f"{prefix}{manifest_path.name}"

    s3.upload_file(
        str(enc_path),
        bucket,
        enc_key,
        ExtraArgs={"ServerSideEncryption": "AES256", "Metadata": metadata},
    )
    s3.upload_file(
        str(manifest_path),
        bucket,
        man_key,
        ExtraArgs={"ServerSideEncryption": "AES256", "ContentType": "application/json"},
    )
    print(f"[S3] Uploaded s3://{bucket}/{enc_key} and manifest")


def _build_azure_blob_service() -> BlobServiceClient:
    conn_str = os.environ.get("AZURE_STORAGE_CONNECTION_STRING", "").strip()
    if conn_str:
        return BlobServiceClient.from_connection_string(conn_str)

    account_name = os.environ["AZURE_STORAGE_ACCOUNT_NAME"].strip()
    sas_token = os.environ.get("AZURE_STORAGE_SAS_TOKEN", "").strip().lstrip("?")
    account_url = f"https://{account_name}.blob.core.windows.net"

    if sas_token:
        return BlobServiceClient(account_url=account_url, credential=sas_token)
    return BlobServiceClient(account_url=account_url, credential=DefaultAzureCredential())


def upload_to_azure(container: str, enc_path: Path, manifest_path: Path, metadata: dict[str, str]) -> None:
    service = _build_azure_blob_service()
    container_client = service.get_container_client(container)

    with enc_path.open("rb") as f:
        container_client.upload_blob(
            name=enc_path.name,
            data=f,
            overwrite=False,
            metadata=metadata,
        )

    with manifest_path.open("rb") as f:
        container_client.upload_blob(
            name=manifest_path.name,
            data=f,
            overwrite=False,
            metadata={"type": "manifest", "target_backup": enc_path.name},
        )
    print(f"[Azure Blob] Vaulted {enc_path.name} and manifest to container '{container}'")


def main() -> int:
    parser = argparse.ArgumentParser(description="AirGapVault Multi-Cloud Backup Worker")
    parser.add_argument("--dry-run", action="store_true", help="Run local synthetic dump + age encryption test without cloud uploads")
    args = parser.parse_args()

    ts_slug = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    db_name = os.environ.get("PGDATABASE", "airgapdemo")
    base_name = f"backup-{db_name}-{ts_slug}"

    with tempfile.TemporaryDirectory(prefix="airgap-backup-") as tmp:
        tmp_dir = Path(tmp)
        sql_path = tmp_dir / f"{base_name}.sql"
        enc_path = tmp_dir / f"{base_name}.sql.age"
        manifest_path = tmp_dir / f"{base_name}.manifest.json"

        if args.dry_run:
            sql_path.write_text(
                "CREATE TABLE IF NOT EXISTS dry_run_check (id INT PRIMARY KEY, note TEXT);\n"
                "INSERT INTO dry_run_check VALUES (1, 'airgapvault-ok') ON CONFLICT DO NOTHING;\n",
                encoding="utf-8",
            )
            age_pub = os.environ.get("AGE_PUBLIC_KEY", "").strip()
            if not age_pub:
                key_out = subprocess.run(["age-keygen"], capture_output=True, text=True, check=True)
                for line in (key_out.stdout + "\n" + key_out.stderr).splitlines():
                    if "public key:" in line:
                        age_pub = line.split("public key:")[1].strip()
                        break
        else:
            age_pub = os.environ["AGE_PUBLIC_KEY"].strip()
            print(f"[Backup] Dumping PostgreSQL database '{db_name}'...")
            run_pg_dump(sql_path)

        plaintext_sha256 = sha256_file(sql_path)
        print(f"[Backup] Plaintext SQL SHA-256: {plaintext_sha256}")

        encrypt_with_age(sql_path, enc_path, age_pub)
        ciphertext_sha256 = sha256_file(enc_path)
        print(f"[Backup] Encrypted archive created ({enc_path.stat().st_size} bytes)")

        manifest = {
            "backup_file": enc_path.name,
            "database": db_name,
            "created_at_utc": datetime.now(timezone.utc).isoformat(),
            "encryption": "age",
            "plaintext_sha256": plaintext_sha256,
            "ciphertext_sha256": ciphertext_sha256,
            "plaintext_bytes": sql_path.stat().st_size,
            "ciphertext_bytes": enc_path.stat().st_size,
        }
        manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")

        if args.dry_run:
            print("[Dry-Run] Success! Manifest preview:")
            print(json.dumps(manifest, indent=2))
            return 0

        blob_meta = {
            "sha256": plaintext_sha256,
            "ciphertext_sha256": ciphertext_sha256,
            "encrypted": "age",
            "database": db_name,
        }

        s3_bucket = os.environ.get("AWS_S3_BUCKET", "").strip()
        if s3_bucket:
            upload_to_s3(
                bucket=s3_bucket,
                prefix=os.environ.get("AWS_S3_PREFIX", "backups/"),
                enc_path=enc_path,
                manifest_path=manifest_path,
                metadata=blob_meta,
            )

        azure_container = os.environ.get("AZURE_STORAGE_CONTAINER_NAME", "vault-backups").strip()
        if os.environ.get("AZURE_STORAGE_ACCOUNT_NAME") or os.environ.get("AZURE_STORAGE_CONNECTION_STRING"):
            upload_to_azure(
                container=azure_container,
                enc_path=enc_path,
                manifest_path=manifest_path,
                metadata=blob_meta,
            )

    print("[Backup] Multi-cloud backup completed cleanly.")
    return 0


if __name__ == "__main__":
    sys.exit(main())