#!/usr/bin/env bash
set -euo pipefail

# AirGapVault v2 ? Safe Layer 2 Teardown & Zero-Waste Audit
# Empties Governance-mode S3 object versions (pure AWS CLI, zero Python/jq deps),
# destroys infra/02-aws-demo, and verifies 0 leftover EBS volumes or Elastic IPs.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${ROOT_DIR}/infra/02-aws-demo"
AWS_REGION="ap-south-1"

echo "=== [1/3] Checking for Layer 2 S3 bucket to purge Governance-locked versions ==="
terraform -chdir="${TF_DIR}" init -input=false >/dev/null
S3_BUCKET="$(terraform -chdir="${TF_DIR}" output -raw s3_bucket_name 2>/dev/null || true)"

if [[ -n "${S3_BUCKET}" ]]; then
  echo "  Purging all object versions and delete markers from s3://${S3_BUCKET}..."
  for KIND in Versions DeleteMarkers; do
    while read -r KEY VID; do
      [[ -z "${KEY}" || "${KEY}" == "None" ]] && continue
      aws s3api delete-object \
        --region "${AWS_REGION}" \
        --bucket "${S3_BUCKET}" \
        --key "${KEY}" \
        --version-id "${VID}" \
        --bypass-governance-retention >/dev/null
    done < <(aws s3api list-object-versions \
      --region "${AWS_REGION}" \
      --bucket "${S3_BUCKET}" \
      --query "${KIND}[*].[Key,VersionId]" \
      --output text 2>/dev/null | tr -d '\r')
  done
  echo "  Bucket s3://${S3_BUCKET} is now empty."
else
  echo "  No active Layer 2 S3 bucket output found; proceeding to destroy."
fi

echo "=== [2/3] Destroying Layer 2 Terraform stack (infra/02-aws-demo) ==="
terraform -chdir="${TF_DIR}" destroy -auto-approve -input=false

echo "=== [3/3] Post-destroy AWS zero-waste audit (${AWS_REGION}) ==="
UNATTACHED_EBS="$(aws ec2 describe-volumes \
  --region "${AWS_REGION}" \
  --filters "Name=status,Values=available" \
  --query "length(Volumes)" \
  --output text | tr -d '\r')"

UNASSOCIATED_EIP="$(aws ec2 describe-addresses \
  --region "${AWS_REGION}" \
  --query "length(Addresses[?AssociationId==null])" \
  --output text | tr -d '\r')"

RUNNING_DEMO_EC2="$(aws ec2 describe-instances \
  --region "${AWS_REGION}" \
  --filters "Name=tag:Project,Values=AirGapVault" "Name=tag:Layer,Values=02-aws-demo" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query "length(Reservations[].Instances[])" \
  --output text | tr -d '\r')"

echo "  Unattached EBS volumes : ${UNATTACHED_EBS}"
echo "  Unassociated ElasticIPs: ${UNASSOCIATED_EIP}"
echo "  Active Layer 2 EC2s    : ${RUNNING_DEMO_EC2}"

if [[ "${UNATTACHED_EBS}" != "0" || "${UNASSOCIATED_EIP}" != "0" || "${RUNNING_DEMO_EC2}" != "0" ]]; then
  echo "ERROR: Leftover AWS resources detected! Inspect ap-south-1 immediately." >&2
  exit 1
fi

echo "=== PASS: Layer 2 cleanly destroyed. Idle AWS cost back to \$0.00! ==="
