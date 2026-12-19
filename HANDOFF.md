# HANDOFF.md — AirGapVault v2

**Last Updated:** 2026-12-19
**Last Completed Phase:** Phase 1 — Layer 1 Foundation (`infra/01-foundation`) (`PASSED`)
**Next Active Phase:** Phase 2 — Containerized App, Backup Worker & Restore Verifier (`app/`)

---

## 1. Completed & Verified State

### Phase 0 — Cloud & State Bootstrap (`PASSED`)
* **Repository:** `https://github.com/nashadpk/airgapvault.git` (`main`, local path `C:\AirGapVault`)
* **Windows CLIs Verified:** `git`, `terraform v1.17.3`, `aws-cli 2.37.9`, `az 2.94.1`, `gh 2.108.0`
* **AWS (`ap-south-1` Mumbai):** Paid plan account authenticated as `airgap-bootstrap-admin`; Phase 0 `$0.01` Zero-Spend Budget active.
* **Microsoft Azure (`centralindia` Pune):** `Azure subscription 1` authenticated via `az login`; resource providers registered (`Microsoft.Storage`, `Microsoft.App`, `Microsoft.ManagedIdentity`, `Microsoft.Consumption`).
* **HCP Terraform:** Organization `airgapvault`, workspaces `01-foundation` and `02-aws-demo` in **Local** execution mode with remote state sharing enabled.
* **Grafana Cloud:** Free stack provisioned with `glsa_` Service Account token stored safely outside Git (wiring deferred to **Phase 4**).

### Phase 1 — Layer 1 Foundation (`PASSED`)
* **Created Modules & Stack:** `infra/01-foundation/`, `infra/modules/aws-vpc/`, `infra/modules/aws-iam-oidc/`, `infra/modules/aws-hygiene-janitor/`, `infra/modules/azure-vault-ui/`, and `app/lambda-janitor/handler.py`.
* **Verified AWS (`ap-south-1`) Outputs:**
  * VPC (`10.20.0.0/16`): `vpc-0c89e4ab31ed5e78a`
  * Public Subnets: `subnet-078512e1b4b7b1297`, `subnet-050e0f4cd9500566e` (`map_public_ip_on_launch = false`)
  * Private Subnets: `subnet-08966f7a3f9d90a42`, `subnet-0f0aafe45de49c2b4` (no NAT Gateway)
  * Free S3 Gateway VPC Endpoint: `vpce-0a7c39e34989731a2`
  * Baseline Security Groups: `demo_k3s` (`sg-06b112fba7f85667c`), `private_db` (`sg-07d1b819605197bdc`)
  * GitHub OIDC IAM Roles: `arn:aws:iam::353452453998:role/airgapvault-gha-plan-ro` (RO), `arn:aws:iam::353452453998:role/airgapvault-gha-demo-deployer` (`main` branch only)
  * DynamoDB Table (`PROVISIONED` 5 RCU / 5 WCU): `airgapvault-dr-audit` (`arn:aws:dynamodb:ap-south-1:353452453998:table/airgapvault-dr-audit`)
  * Hygiene Janitor Lambda: `airgapvault-hygiene-janitor` (EventBridge daily `00:30 IST`)
  * SNS Alert Topic: `arn:aws:sns:ap-south-1:353452453998:airgapvault-hygiene-alerts` (confirmed for `nashadpk02@gmail.com`)
* **Verified Azure (`centralindia`) Outputs:**
  * Resource Group: `rg-airgapvault-foundation` (RG Consumption Budget active)
  * Blob Vault Storage Account (`Standard_LRS`, `Hot`): `stairgapvaultckd4w1` / container `vault-backups` (unlocked 7-day immutability policy, `enable_worm_lock = false`)
  * User-Assigned Managed Identity (`Storage Blob Data Reader`): client ID `e3932555-e316-427a-ac1b-a3823b4af3ac`
  * Azure Container App (Consumption, no Log Analytics workspace, `min_replicas = 0`, `0.25 vCPU / 0.5 GiB`): `https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io`

### Phase 1 Verification Gate Evidence
* `aws lambda invoke --function-name airgapvault-hygiene-janitor --payload file://payload.json` returned `StatusCode: 200`, `status: CLEAN`, `total_findings: 0`, `notified: true`.
* `aws dynamodb scan --table-name airgapvault-dr-audit` confirmed `HYGIENE#SCAN` audit record (`2026-12-19T08:24:15.769722+00:00`) written cleanly.
* SNS alert email delivered to `nashadpk02@gmail.com`.
* `Invoke-WebRequest` against `https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io` returned `200 OK`; `az containerapp show` confirmed `status: Running` and Consumption scale-to-zero (`minReplicas: null`).
* AWS Cost Explorer and Azure Cost Management both verified at **$0.00**.

---

## 2. Open Items / Guardrail Reminders
* Keep `infra/01-foundation/terraform.tfvars` strictly git-ignored (contains `azure_subscription_id`).
* Keep Azure Container App on Consumption (`min_replicas = 0`, `0.25 vCPU / 0.5 GiB`, no Log Analytics workspace) when swapping from the placeholder image to `ghcr.io/nashadpk/airgapvault-api-ui` (port `8000`) in Phase 2.
* For Phase 2 `api-ui` read access to AWS DynamoDB from Azure Container Apps, decide on an IAM-least-privilege read-only pattern (or temporary/scoped read credential via Container App secret—never committed to Git) without introducing always-on AWS compute.
* Grafana Cloud wiring (`infra/modules/grafana-observability`) remains deferred until **Phase 4**.

---

## 3. Exact Next 3 Steps (Phase 2)
1. Start a Phase 2 **Plan Before Code** session for `app/api-ui/`, `app/backup-worker/`, and `app/restore-verifier/` (FastAPI + Recovery Readiness UI, `pg_dump` + `age` + S3/Azure Blob sync, and ephemeral PostgreSQL SQL checksum + Prometheus `/metrics` exporter).
2. Build all three Docker images, run local Trivy scans (`0` Critical CVEs), and push public packages to `ghcr.io/nashadpk/`.
3. Update `ui_container_image` and `ui_target_port = 8000` in `infra/01-foundation` (`terraform apply`), verify the live Recovery Readiness UI renders DynamoDB history and `AWS Stack: Hibernated` status at `https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io`, and pass the Phase 2 Verification Gate.