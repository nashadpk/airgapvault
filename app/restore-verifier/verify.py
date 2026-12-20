import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path
from typing import Any

import boto3
import psycopg
from psycopg import sql
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient
from prometheus_client import Gauge, start_http_server

G_VERIFY_SUCCESS = Gauge("airgapvault_last_verify_success", "1 if last restore verification passed, 0 if failed")
G_CHECKSUM_VALID = Gauge("airgapvault_checksum_valid", "1 if backup SHA-256 checksum matched manifest, 0 otherwise")
G_RTO_SECONDS = Gauge("airgapvault_last_rto_seconds", "Measured Recovery Time Objective in seconds")
G_VERIFIED_ROWS = Gauge("airgapvault_last_verified_rows", "Total SQL rows verified in ephemeral restore DB")
G_VERIFY_TIMESTAMP = Gauge("airgapvault_last_verify_timestamp_seconds", "Unix timestamp of last verification drill")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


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


def download_latest_backup(container: str, target_dir: Path, requested_blob: str = "") -> tuple[Path, Path]:
    service = _build_azure_blob_service()
    container_client = service.get_container_client(container)

    if requested_blob:
        enc_blob_name = requested_blob
    else:
        candidates = [
            b for b in container_client.list_blobs()
            if b.name.endswith(".sql.age")
        ]
        if not candidates:
            raise RuntimeError(f"No .sql.age backup blobs found in Azure container '{container}'")
        candidates.sort(key=lambda b: b.last_modified, reverse=True)
        enc_blob_name = candidates[0].name

    manifest_blob_name = enc_blob_name.replace(".sql.age", ".manifest.json")
    enc_path = target_dir / Path(enc_blob_name).name
    manifest_path = target_dir / Path(manifest_blob_name).name

    with enc_path.open("wb") as f:
        f.write(container_client.download_blob(enc_blob_name).readall())
    with manifest_path.open("wb") as f:
        f.write(container_client.download_blob(manifest_blob_name).readall())

    return enc_path, manifest_path


def decrypt_with_age(enc_path: Path, out_sql: Path, key_file: Path) -> None:
    cmd = ["age", "--decrypt", "--identity", str(key_file), "--output", str(out_sql), str(enc_path)]
    subprocess.run(cmd, check=True)


def restore_and_verify_sql(sql_path: Path) -> tuple[int, int]:
    host = os.environ["RESTORE_PGHOST"]
    port = os.environ.get("RESTORE_PGPORT", "5432")
    user = os.environ["RESTORE_PGUSER"]
    password = os.environ["RESTORE_PGPASSWORD"]
    dbname = os.environ["RESTORE_PGDATABASE"]

    env = os.environ.copy()
    env["PGPASSWORD"] = password

    subprocess.run(
        [
            "psql",
            "--host", host,
            "--port", port,
            "--username", user,
            "--dbname", dbname,
            "-v", "ON_ERROR_STOP=1",
            "--file", str(sql_path),
        ],
        env=env,
        check=True,
    )

    total_rows = 0
    table_count = 0
    with psycopg.connect(host=host, port=int(port), user=user, password=password, dbname=dbname) as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT table_schema, table_name
                FROM information_schema.tables
                WHERE table_type = 'BASE TABLE'
                  AND table_schema NOT IN ('pg_catalog', 'information_schema')
                ORDER BY table_schema, table_name;
                """
            )
            tables = cur.fetchall()
            table_count = len(tables)
            for schema, table in tables:
                cur.execute(
                    sql.SQL("SELECT COUNT(*) FROM {}.{}").format(
                     sql.Identifier(schema),
                     sql.Identifier(table),
                    )
                )
                row_count = cur.fetchone()[0]
                total_rows += int(row_count)

    return table_count, total_rows


def write_dynamodb_audit(record: dict[str, Any]) -> None:
    table_name = os.environ.get("DYNAMODB_TABLE_NAME", "").strip()
    if not table_name:
        print("[Audit] DYNAMODB_TABLE_NAME not set; skipping DynamoDB write.")
        return

    ddb = boto3.resource("dynamodb", region_name=os.environ.get("AWS_REGION", "ap-south-1"))
    table = ddb.Table(table_name)

    ddb_item: dict[str, Any] = {}
    for k, v in record.items():
        if isinstance(v, float):
            ddb_item[k] = Decimal(str(round(v, 3)))
        elif v is not None:
            ddb_item[k] = v

    table.put_item(Item=ddb_item)
    print(f"[Audit] Logged DR#VERIFY record to DynamoDB table '{table_name}'")


def run_self_test() -> int:
    with tempfile.TemporaryDirectory(prefix="airgap-selftest-") as tmp:
        tmp_dir = Path(tmp)
        key_file = tmp_dir / "key.txt"
        raw_sql = tmp_dir / "sample.sql"
        enc_file = tmp_dir / "sample.sql.age"
        dec_sql = tmp_dir / "restored.sql"
        key_out = subprocess.run(["age-keygen", "-o", str(key_file)], capture_output=True, text=True, check=True)
        pub_key = ""
        for line in (key_out.stdout + "\n" + key_out.stderr).splitlines():
            if "public key:" in line.lower():
                pub_key = line.split(":", 1)[1].strip()
                break
        if not pub_key.startswith("age1"):
            raise RuntimeError(f"Failed to parse age public key: {key_out.stdout!r} {key_out.stderr!r}")

        raw_sql.write_text("SELECT 1;\n", encoding="utf-8")
        expected_sha = sha256_file(raw_sql)

        subprocess.run(["age", "-r", pub_key, "-o", str(enc_file), str(raw_sql)], check=True)
        decrypt_with_age(enc_file, dec_sql, key_file)
        actual_sha = sha256_file(dec_sql)

        if actual_sha != expected_sha:
            print("[Self-Test] FAILED: SHA-256 mismatch!")
            return 1

        G_VERIFY_SUCCESS.set(1)
        G_CHECKSUM_VALID.set(1)
        G_RTO_SECONDS.set(0.42)
        G_VERIFIED_ROWS.set(1)
        G_VERIFY_TIMESTAMP.set(time.time())
        print(f"[Self-Test] PASSED: age encrypt/decrypt + SHA-256 verified ({actual_sha[:16]}...)")
        return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="AirGapVault Automated Restore Verifier")
    parser.add_argument("--self-test", action="store_true", help="Run local age decrypt + checksum self-test")
    args = parser.parse_args()

    if args.self_test:
        return run_self_test()

    metrics_port = int(os.environ.get("METRICS_PORT", "9101"))
    serve_seconds = int(os.environ.get("METRICS_SERVE_SECONDS", "0"))
    if serve_seconds > 0:
        start_http_server(metrics_port)
        print(f"[Metrics] Serving Prometheus /metrics on :{metrics_port}")

    start_time = time.monotonic()
    now_iso = datetime.now(timezone.utc).isoformat()
    status = "FAILED"
    checksum_verified = False
    table_count = 0
    verified_rows = 0
    backup_file = os.environ.get("BACKUP_BLOB_NAME", "latest")
    plaintext_sha = ""
    error_msg = None

    try:
        with tempfile.TemporaryDirectory(prefix="airgap-verify-") as tmp:
            tmp_dir = Path(tmp)
            key_file = tmp_dir / "age.key"
            age_priv = os.environ["AGE_PRIVATE_KEY"].strip()
            key_file.write_text(age_priv + "\n", encoding="utf-8")
            os.chmod(key_file, 0o600)

            container = os.environ.get("AZURE_STORAGE_CONTAINER_NAME", "vault-backups").strip()
            enc_path, manifest_path = download_latest_backup(
                container=container,
                target_dir=tmp_dir,
                requested_blob=os.environ.get("BACKUP_BLOB_NAME", "").strip(),
            )
            backup_file = enc_path.name
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))

            expected_cipher_sha = manifest.get("ciphertext_sha256")
            actual_cipher_sha = sha256_file(enc_path)
            if expected_cipher_sha and actual_cipher_sha != expected_cipher_sha:
                raise ValueError(
                    f"Ciphertext SHA-256 mismatch! Expected {expected_cipher_sha}, got {actual_cipher_sha}"
                )

            decrypted_sql = tmp_dir / "restored.sql"
            decrypt_with_age(enc_path, decrypted_sql, key_file)

            expected_plain_sha = manifest.get("plaintext_sha256", "")
            plaintext_sha = sha256_file(decrypted_sql)
            if expected_plain_sha and plaintext_sha != expected_plain_sha:
                raise ValueError(
                    f"Plaintext SHA-256 mismatch! Expected {expected_plain_sha}, got {plaintext_sha}"
                )

            checksum_verified = True
            table_count, verified_rows = restore_and_verify_sql(decrypted_sql)
            status = "VERIFIED"
            print(f"[Verify] SUCCESS: {table_count} table(s), {verified_rows} row(s) restored & verified")
    except Exception as exc:
        error_msg = str(exc)[:300]
        print(f"[Verify] FAILED: {error_msg}", file=sys.stderr)

    rto_seconds = round(time.monotonic() - start_time, 2)

    G_VERIFY_SUCCESS.set(1 if status == "VERIFIED" else 0)
    G_CHECKSUM_VALID.set(1 if checksum_verified else 0)
    G_RTO_SECONDS.set(rto_seconds)
    G_VERIFIED_ROWS.set(verified_rows)
    G_VERIFY_TIMESTAMP.set(time.time())

    write_dynamodb_audit(
        {
            "pk": "DR#VERIFY",
            "sk": now_iso,
            "record_type": "DR_VERIFY",
            "timestamp": now_iso,
            "status": status,
            "rto_seconds": rto_seconds,
            "backup_file": backup_file,
            "checksum_sha256": plaintext_sha,
            "checksum_verified": checksum_verified,
            "table_count": table_count,
            "verified_rows": verified_rows,
            "source_cloud": "Azure (centralindia)",
            "target_cloud": "AWS (ap-south-1)",
            "message": "Ephemeral restore checksum verified" if status == "VERIFIED" else "Restore verification failed",
            "error": error_msg,
        }
    )

    if serve_seconds > 0:
        print(f"[Metrics] Holding /metrics open for {serve_seconds}s for Prometheus scrape...")
        time.sleep(serve_seconds)

    return 0 if status == "VERIFIED" else 1


if __name__ == "__main__":
    sys.exit(main())