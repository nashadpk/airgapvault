#!/usr/bin/env bash
set -euo pipefail

# AirGapVault v2 — Layer 2 Ephemeral AWS Demo Bring-Up Wrapper
# Provisions infra/02-aws-demo, waits for k3s over SSM, mints a short-lived
# Azure Blob container SAS token + runtime age keypair, and deploys the Helm chart.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="${ROOT_DIR}/infra/02-aws-demo"
CHART_DIR="${ROOT_DIR}/charts/airgapvault"
AWS_REGION="ap-south-1"
NAMESPACE="airgapvault"

echo "=== [1/6] Applying Layer 2 Terraform stack (infra/02-aws-demo) ==="
terraform -chdir="${TF_DIR}" init -input=false
terraform -chdir="${TF_DIR}" apply -auto-approve -input=false

INSTANCE_ID="$(terraform -chdir="${TF_DIR}" output -raw instance_id)"
S3_BUCKET="$(terraform -chdir="${TF_DIR}" output -raw s3_bucket_name)"
DDB_TABLE="$(terraform -chdir="${TF_DIR}" output -raw dynamodb_table_name)"
AZURE_ACCOUNT="$(terraform -chdir="${TF_DIR}" output -raw azure_storage_account_name)"
AZURE_CONTAINER="$(terraform -chdir="${TF_DIR}" output -raw azure_vault_container_name)"
AZURE_UI_URL="$(terraform -chdir="${TF_DIR}" output -raw azure_container_app_url)"

echo "  EC2 Instance : ${INSTANCE_ID}"
echo "  S3 Bucket    : ${S3_BUCKET}"
echo "  DynamoDB     : ${DDB_TABLE}"
echo "  Azure Vault  : ${AZURE_ACCOUNT}/${AZURE_CONTAINER}"

echo "=== [2/6] Waiting for EC2 instance to register with AWS SSM ==="
for i in $(seq 1 40); do
  PING="$(aws ssm describe-instance-information \
    --region "${AWS_REGION}" \
    --filters "Key=InstanceIds,Values=${INSTANCE_ID}" \
    --query "InstanceInformationList[0].PingStatus" \
    --output text 2>/dev/null || echo "None")"
  if [[ "${PING}" == "Online" ]]; then
    echo "  SSM agent is Online."
    break
  fi
  echo "  Waiting for SSM (${i}/40)..."
  sleep 10
done

echo "=== [3/6] Waiting for k3s + Helm cloud-init bootstrap ==="
for i in $(seq 1 30); do
  CMD_ID="$(aws ssm send-command \
    --region "${AWS_REGION}" \
    --instance-ids "${INSTANCE_ID}" \
    --document-name "AWS-RunShellScript" \
    --parameters 'commands=["test -f /var/log/airgapvault-bootstrap-ready && echo READY || echo WAITING"]' \
    --query "Command.CommandId" \
    --output text)"
  sleep 5
  OUT="$(aws ssm get-command-invocation \
    --region "${AWS_REGION}" \
    --command-id "${CMD_ID}" \
    --instance-id "${INSTANCE_ID}" \
    --query "StandardOutputContent" \
    --output text 2>/dev/null || echo "WAITING")"
  if echo "${OUT}" | grep -q "READY"; then
    echo "  k3s + Helm bootstrap is READY."
    break
  fi
  echo "  Bootstrap still running (${i}/30)..."
  sleep 10
done

echo "=== [4/6] Generating short-lived (2h) container-scoped Azure Blob SAS token ==="
EXPIRY_UTC="$(python3 -c 'from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc) + timedelta(hours=2)).strftime("%Y-%m-%dT%H:%MZ"))' 2>/dev/null \
  || python -c 'from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc) + timedelta(hours=2)).strftime("%Y-%m-%dT%H:%MZ"))')"

AZURE_SAS_TOKEN="$(az storage container generate-sas \
  --account-name "${AZURE_ACCOUNT}" \
  --name "${AZURE_CONTAINER}" \
  --permissions racwl \
  --expiry "${EXPIRY_UTC}" \
  --https-only \
  --output tsv)"

echo "=== [5/6] Generating runtime age encryption keypair (never committed to Git) ==="
AGE_KEY_OUTPUT="$(docker run --rm --entrypoint age-keygen ghcr.io/nashadpk/airgapvault-backup-worker:v2.0.0 2>&1)"
AGE_PUBLIC_KEY="$(echo "${AGE_KEY_OUTPUT}" | grep -E '^# public key:' | awk '{print $NF}' | tr -d '\r')"
AGE_PRIVATE_KEY="$(echo "${AGE_KEY_OUTPUT}" | grep -E '^AGE-SECRET-KEY-' | tr -d '\r')"
PG_PASSWORD="AirGapDemo_$(date +%s)"

echo "=== [6/6] Uploading Helm chart & deploying AirGapVault into k3s via SSM ==="
CHART_B64="$(tar -C "${ROOT_DIR}/charts" -czf - airgapvault | base64 | tr -d '\n\r')"

REMOTE_SCRIPT="$(cat <<EOF
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
export PATH=\$PATH:/usr/local/bin

mkdir -p /tmp/airgapvault-deploy
echo '${CHART_B64}' | base64 -d | tar -xzf - -C /tmp/airgapvault-deploy

kubectl create namespace ${NAMESPACE} --dry-run=client -o yaml | kubectl apply -f -

kubectl -n ${NAMESPACE} create secret generic airgapvault-runtime-secrets \
  --from-literal=PGPASSWORD='${PG_PASSWORD}' \
  --from-literal=AGE_PUBLIC_KEY='${AGE_PUBLIC_KEY}' \
  --from-literal=AGE_PRIVATE_KEY='${AGE_PRIVATE_KEY}' \
  --from-literal=AZURE_STORAGE_SAS_TOKEN='${AZURE_SAS_TOKEN}' \
  --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install airgapvault /tmp/airgapvault-deploy/airgapvault \
  --namespace ${NAMESPACE} \
  -f /tmp/airgapvault-deploy/airgapvault/values-demo.yaml \
  --set aws.s3Bucket='${S3_BUCKET}' \
  --set global.dynamodbTableName='${DDB_TABLE}' \
  --set global.azureStorageAccountName='${AZURE_ACCOUNT}' \
  --set global.azureStorageContainerName='${AZURE_CONTAINER}'

kubectl -n ${NAMESPACE} rollout status deployment/airgapvault-postgres-source --timeout=120s
kubectl -n ${NAMESPACE} get pods,cronjobs
EOF
)"

DEPLOY_PARAMS="$(python3 -c 'import json,sys; print(json.dumps({"commands":[sys.stdin.read()]}))' <<< "${REMOTE_SCRIPT}" 2>/dev/null \
  || python -c 'import json,sys; print(json.dumps({"commands":[sys.stdin.read()]}))' <<< "${REMOTE_SCRIPT}")"

DEPLOY_CMD_ID="$(aws ssm send-command \
  --region "${AWS_REGION}" \
  --instance-ids "${INSTANCE_ID}" \
  --document-name "AWS-RunShellScript" \
  --parameters "${DEPLOY_PARAMS}" \
  --query "Command.CommandId" \
  --output text)"

aws ssm wait command-executed \
  --region "${AWS_REGION}" \
  --command-id "${DEPLOY_CMD_ID}" \
  --instance-id "${INSTANCE_ID}"

aws ssm get-command-invocation \
  --region "${AWS_REGION}" \
  --command-id "${DEPLOY_CMD_ID}" \
  --instance-id "${INSTANCE_ID}" \
  --query "StandardOutputContent" \
  --output text

echo ""
echo "=== AirGapVault Layer 2 Demo is LIVE! ==="
echo "Recovery Readiness UI : ${AZURE_UI_URL}"
echo "Connect via SSM       : aws ssm start-session --target ${INSTANCE_ID} --region ${AWS_REGION}"
echo "Run Backup Drill      : kubectl -n ${NAMESPACE} create job --from=cronjob/airgapvault-backup-worker backup-drill-1"
echo "Run Restore Drill     : kubectl -n ${NAMESPACE} create job --from=cronjob/airgapvault-restore-verifier restore-drill-1"
echo "Teardown when done    : ./scripts/destroy.sh"
