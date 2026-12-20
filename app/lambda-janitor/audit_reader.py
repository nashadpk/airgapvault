import hmac
import json
import os
from decimal import Decimal
from typing import Any

import boto3

DYNAMODB_TABLE_NAME = os.environ.get("DYNAMODB_TABLE_NAME", "airgapvault-dr-audit")
AUDIT_API_TOKEN = os.environ.get("AUDIT_API_TOKEN", "")

ALLOWED_FIELDS = {
    "pk",
    "sk",
    "record_type",
    "timestamp",
    "status",
    "rto_seconds",
    "backup_file",
    "checksum_sha256",
    "checksum_verified",
    "verified_rows",
    "table_count",
    "total_findings",
    "unattached_ebs",
    "unassociated_eips",
    "stale_snapshots",
    "notified",
    "region",
    "source_cloud",
    "target_cloud",
    "message",
    "error",
}

dynamodb = boto3.resource("dynamodb")


def _convert_decimals(value: Any) -> Any:
    if isinstance(value, Decimal):
        return int(value) if value % 1 == 0 else float(value)
    if isinstance(value, list):
        return [_convert_decimals(v) for v in value]
    if isinstance(value, dict):
        return {k: _convert_decimals(v) for k, v in value.items()}
    return value


def _sanitize_item(raw_item: dict[str, Any]) -> dict[str, Any]:
    cleaned: dict[str, Any] = {}
    for key, val in raw_item.items():
        if key in ALLOWED_FIELDS:
            cleaned[key] = _convert_decimals(val)
    if "timestamp" not in cleaned and "sk" in cleaned:
        cleaned["timestamp"] = cleaned["sk"]
    return cleaned


def _response(status_code: int, body: dict[str, Any]) -> dict[str, Any]:
    return {
        "statusCode": status_code,
        "headers": {
            "Content-Type": "application/json",
            "Cache-Control": "no-store",
        },
        "body": json.dumps(body),
    }


def lambda_handler(event: dict[str, Any], _context: Any) -> dict[str, Any]:
    method = (
        event.get("requestContext", {})
        .get("http", {})
        .get("method", "GET")
        .upper()
    )
    if method != "GET":
        return _response(405, {"error": "Method not allowed"})

    headers = {k.lower(): v for k, v in (event.get("headers") or {}).items()}
    provided_token = headers.get("x-audit-token", "")

    if not AUDIT_API_TOKEN or not hmac.compare_digest(provided_token, AUDIT_API_TOKEN):
        return _response(401, {"error": "Unauthorized"})

    query_params = event.get("queryStringParameters") or {}
    try:
        limit = max(1, min(int(query_params.get("limit", "25")), 50))
    except ValueError:
        limit = 25

    table = dynamodb.Table(DYNAMODB_TABLE_NAME)
    items: list[dict[str, Any]] = []
    scan_kwargs: dict[str, Any] = {"Limit": 100}

    while True:
        result = table.scan(**scan_kwargs)
        items.extend(result.get("Items", []))
        last_key = result.get("LastEvaluatedKey")
        if not last_key or len(items) >= 200:
            break
        scan_kwargs["ExclusiveStartKey"] = last_key

    sanitized = [_sanitize_item(item) for item in items]
    sanitized.sort(key=lambda r: str(r.get("timestamp") or r.get("sk") or ""), reverse=True)

    return _response(
        200,
        {
            "table": DYNAMODB_TABLE_NAME,
            "count": len(sanitized[:limit]),
            "items": sanitized[:limit],
        },
    )