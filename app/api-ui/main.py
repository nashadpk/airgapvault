import asyncio
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import httpx
from azure.identity import DefaultAzureCredential, ManagedIdentityCredential
from azure.storage.blob import BlobServiceClient
from fastapi import FastAPI
from fastapi.responses import FileResponse

APP_DIR = Path(__file__).resolve().parent
STATIC_INDEX = APP_DIR / "static" / "index.html"

AUDIT_API_URL = os.getenv("AUDIT_API_URL", "").strip()
AUDIT_API_TOKEN = os.getenv("AUDIT_API_TOKEN", "").strip()
AZURE_STORAGE_ACCOUNT_NAME = os.getenv("AZURE_STORAGE_ACCOUNT_NAME", "").strip()
AZURE_STORAGE_CONTAINER_NAME = os.getenv("AZURE_STORAGE_CONTAINER_NAME", "vault-backups").strip()
AZURE_CLIENT_ID = os.getenv("AZURE_CLIENT_ID", "").strip()
AWS_DEMO_HEALTH_URL = os.getenv("AWS_DEMO_HEALTH_URL", "").strip()

app = FastAPI(title="AirGapVault Recovery Readiness API", version="2.0.0")


def _utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


async def _check_aws_stack_state() -> dict[str, Any]:
    if not AWS_DEMO_HEALTH_URL:
        return {
            "state": "Hibernated",
            "reason": "Layer 2 ephemeral AWS demo stack is off ($0.00 idle)",
        }

    try:
        async with httpx.AsyncClient(timeout=4.0) as client:
            resp = await client.get(AWS_DEMO_HEALTH_URL)
            if resp.status_code < 500:
                return {"state": "Active", "reason": f"Demo endpoint HTTP {resp.status_code}"}
    except Exception:
        pass

    return {
        "state": "Hibernated",
        "reason": "Demo endpoint unreachable — stack scaled down",
    }


def _list_vault_blobs_sync() -> dict[str, Any]:
    if not AZURE_STORAGE_ACCOUNT_NAME:
        return {
            "connected": False,
            "account": None,
            "container": AZURE_STORAGE_CONTAINER_NAME,
            "count": 0,
            "objects": [],
            "note": "AZURE_STORAGE_ACCOUNT_NAME not configured",
        }

    account_url = f"https://{AZURE_STORAGE_ACCOUNT_NAME}.blob.core.windows.net"
    try:
        credential = (
            ManagedIdentityCredential(client_id=AZURE_CLIENT_ID)
            if AZURE_CLIENT_ID
            else DefaultAzureCredential()
        )
        service_client = BlobServiceClient(account_url=account_url, credential=credential)
        container_client = service_client.get_container_client(AZURE_STORAGE_CONTAINER_NAME)

        objects: list[dict[str, Any]] = []
        for blob in container_client.list_blobs(include=["metadata", "immutabilitypolicy"]):
            immutability = getattr(blob, "immutability_policy", None)
            objects.append(
                {
                    "name": blob.name,
                    "size_bytes": blob.size,
                    "last_modified": blob.last_modified.isoformat() if blob.last_modified else None,
                    "metadata": blob.metadata or {},
                    "immutability_mode": getattr(immutability, "policy_mode", None)
                    if immutability
                    else None,
                }
            )

        objects.sort(key=lambda o: o.get("last_modified") or "", reverse=True)
        return {
            "connected": True,
            "account": AZURE_STORAGE_ACCOUNT_NAME,
            "container": AZURE_STORAGE_CONTAINER_NAME,
            "count": len(objects),
            "objects": objects[:25],
            "note": None,
        }
    except Exception as exc:
        return {
            "connected": False,
            "account": AZURE_STORAGE_ACCOUNT_NAME,
            "container": AZURE_STORAGE_CONTAINER_NAME,
            "count": 0,
            "objects": [],
            "note": f"Vault read unavailable: {type(exc).__name__}",
        }


async def _fetch_audit_history() -> dict[str, Any]:
    if not AUDIT_API_URL or not AUDIT_API_TOKEN:
        return {
            "connected": False,
            "count": 0,
            "items": [],
            "latest_dr": None,
            "latest_hygiene": None,
            "note": "Cross-cloud audit bridge not configured yet",
        }

    try:
        async with httpx.AsyncClient(timeout=8.0) as client:
            resp = await client.get(
                AUDIT_API_URL,
                params={"limit": 25},
                headers={"X-Audit-Token": AUDIT_API_TOKEN},
            )
            resp.raise_for_status()
            payload = resp.json()
            items = payload.get("items", [])

            latest_dr = next(
                (i for i in items if str(i.get("pk", "")).startswith("DR#")),
                None,
            )
            latest_hygiene = next(
                (i for i in items if str(i.get("pk", "")).startswith("HYGIENE#")),
                None,
            )
            return {
                "connected": True,
                "count": len(items),
                "items": items,
                "latest_dr": latest_dr,
                "latest_hygiene": latest_hygiene,
                "note": None,
            }
    except Exception as exc:
        return {
            "connected": False,
            "count": 0,
            "items": [],
            "latest_dr": None,
            "latest_hygiene": None,
            "note": f"Audit bridge unreachable: {type(exc).__name__}",
        }


@app.get("/")
async def index() -> FileResponse:
    return FileResponse(STATIC_INDEX)


@app.get("/healthz")
async def healthz() -> dict[str, Any]:
    return {
        "status": "ok",
        "service": "airgapvault-api-ui",
        "timestamp": _utc_now(),
    }


@app.get("/api/status")
async def api_status() -> dict[str, Any]:
    aws_stack = await _check_aws_stack_state()
    return {
        "timestamp": _utc_now(),
        "primary_cloud": "AWS (ap-south-1)",
        "secondary_cloud": "Microsoft Azure (centralindia)",
        "aws_stack": aws_stack,
        "vault_storage_account": AZURE_STORAGE_ACCOUNT_NAME or "unconfigured",
        "vault_container": AZURE_STORAGE_CONTAINER_NAME,
        "audit_bridge_configured": bool(AUDIT_API_URL and AUDIT_API_TOKEN),
    }


@app.get("/api/vault")
async def api_vault() -> dict[str, Any]:
    return await asyncio.to_thread(_list_vault_blobs_sync)


@app.get("/api/audit")
async def api_audit() -> dict[str, Any]:
    return await _fetch_audit_history()


@app.get("/api/overview")
async def api_overview() -> dict[str, Any]:
    aws_stack, vault, audit = await asyncio.gather(
        _check_aws_stack_state(),
        asyncio.to_thread(_list_vault_blobs_sync),
        _fetch_audit_history(),
    )
    return {
        "timestamp": _utc_now(),
        "primary_cloud": "AWS (ap-south-1)",
        "secondary_cloud": "Microsoft Azure (centralindia)",
        "aws_stack": aws_stack,
        "vault": vault,
        "audit": audit,
    }