import datetime
import json
import os
from typing import Any

import boto3


def _utc_now() -> datetime.datetime:
    return datetime.datetime.now(datetime.timezone.utc)


def scan_unattached_volumes(ec2_client: Any) -> list[dict[str, Any]]:
    findings: list[dict[str, Any]] = []
    paginator = ec2_client.get_paginator("describe_volumes")
    for page in paginator.paginate(
        Filters=[{"Name": "status", "Values": ["available"]}]
    ):
        for vol in page.get("Volumes", []):
            findings.append(
                {
                    "volume_id": vol["VolumeId"],
                    "size_gib": vol["Size"],
                    "volume_type": vol["VolumeType"],
                    "az": vol["AvailabilityZone"],
                }
            )
    return findings


def scan_unassociated_eips(ec2_client: Any) -> list[dict[str, Any]]:
    findings: list[dict[str, Any]] = []
    response = ec2_client.describe_addresses()
    for addr in response.get("Addresses", []):
        if "AssociationId" not in addr:
            findings.append(
                {
                    "allocation_id": addr.get("AllocationId", "unknown"),
                    "public_ip": addr.get("PublicIp", "unknown"),
                }
            )
    return findings


def scan_stale_snapshots(
    ec2_client: Any, stale_days: int, now: datetime.datetime
) -> list[dict[str, Any]]:
    findings: list[dict[str, Any]] = []
    cutoff = now - datetime.timedelta(days=stale_days)
    paginator = ec2_client.get_paginator("describe_snapshots")
    for page in paginator.paginate(OwnerIds=["self"]):
        for snap in page.get("Snapshots", []):
            start_time = snap["StartTime"]
            if start_time < cutoff:
                age_days = (now - start_time).days
                findings.append(
                    {
                        "snapshot_id": snap["SnapshotId"],
                        "volume_size_gib": snap["VolumeSize"],
                        "age_days": age_days,
                    }
                )
    return findings


def lambda_handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    region = os.environ.get("AWS_REGION", "ap-south-1")
    table_name = os.environ["DYNAMODB_TABLE_NAME"]
    sns_topic_arn = os.environ["SNS_TOPIC_ARN"]
    stale_days = int(os.environ.get("STALE_SNAPSHOT_DAYS", "7"))
    force_notify = bool((event or {}).get("force_notify", False))

    now = _utc_now()
    timestamp_iso = now.isoformat()

    ec2 = boto3.client("ec2", region_name=region)
    dynamodb = boto3.resource("dynamodb", region_name=region)
    sns = boto3.client("sns", region_name=region)

    unattached_volumes = scan_unattached_volumes(ec2)
    unassociated_eips = scan_unassociated_eips(ec2)
    stale_snapshots = scan_stale_snapshots(ec2, stale_days, now)

    total_findings = (
        len(unattached_volumes) + len(unassociated_eips) + len(stale_snapshots)
    )
    status = "ALERT" if total_findings > 0 else "CLEAN"

    audit_record = {
        "pk": "HYGIENE#SCAN",
        "sk": timestamp_iso,
        "record_type": "hygiene_scan",
        "region": region,
        "status": status,
        "total_findings": total_findings,
        "unattached_volumes_count": len(unattached_volumes),
        "unassociated_eips_count": len(unassociated_eips),
        "stale_snapshots_count": len(stale_snapshots),
        "details_json": json.dumps(
            {
                "unattached_volumes": unattached_volumes,
                "unassociated_eips": unassociated_eips,
                "stale_snapshots": stale_snapshots,
            }
        ),
    }

    dynamodb.Table(table_name).put_item(Item=audit_record)

    notified = False
    if total_findings > 0 or force_notify:
        subject = f"[AirGapVault] Hygiene Scan {status} ({region}): {total_findings} finding(s)"
        message_lines = [
            f"AirGapVault Cost & Hygiene Scan — {timestamp_iso}",
            f"Region: {region}",
            f"Status: {status}",
            f"Total Findings: {total_findings}",
            f"  - Unattached EBS Volumes: {len(unattached_volumes)}",
            f"  - Unassociated Elastic IPs: {len(unassociated_eips)}",
            f"  - Stale Snapshots (>{stale_days}d): {len(stale_snapshots)}",
            "",
            "Details:",
            json.dumps(
                {
                    "unattached_volumes": unattached_volumes,
                    "unassociated_eips": unassociated_eips,
                    "stale_snapshots": stale_snapshots,
                },
                indent=2,
            ),
        ]
        sns.publish(
            TopicArn=sns_topic_arn,
            Subject=subject[:100],
            Message="\n".join(message_lines),
        )
        notified = True

    return {
        "status": status,
        "timestamp": timestamp_iso,
        "region": region,
        "total_findings": total_findings,
        "notified": notified,
        "counts": {
            "unattached_volumes": len(unattached_volumes),
            "unassociated_eips": len(unassociated_eips),
            "stale_snapshots": len(stale_snapshots),
        },
    }