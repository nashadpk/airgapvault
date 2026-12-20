# HANDOFF.md — AirGapVault v2

**Last Updated:** 2026-12-20
**Last Completed Phase:** Phase 3 — Layer 2 Ephemeral AWS Demo & Helm (`infra/02-aws-demo` + `charts/airgapvault`) (`PASSED`)
**Next Active Phase:** Phase 4 — Monitoring-as-Code (`grafana-observability`)

---

## 1. Completed & Verified State

### Phase 0 — Cloud & State Bootstrap (`PASSED`)
* **Repository:** `https://github.com/nashadpk/airgapvault.git` (`main`, local path `C:\AirGapVault`)
* **Windows CLIs Verified:** `git`, `terraform v1.17.3`, `aws-cli 2.37.9`, `az 2.94.1`, `gh 2.108.0`, `docker` (Docker Desktop + WSL 2)
* **AWS (`ap-south-1` Mumbai):** Paid plan account authenticated as `airgap-bootstrap-admin`; Phase 0 `$0.01` Zero-Spend Budget active.
* **Microsoft Azure (`centralindia` Pune):** `Azure subscription 1` authenticated via `az login`; resource providers registered.
* **HCP Terraform:** Organization `airgapvault`, workspaces `01-foundation` and `02-aws-demo` in **Local** execution mode with remote state sharing enabled.
* **Grafana Cloud:** Free stack provisioned with `glsa_` Service Account token stored safely outside Git (wiring active in **Phase 4**).

### Phase 1 — Layer 1 Foundation (`PASSED`)
* **Created Modules & Stack:** `infra/01-foundation/`, `infra/modules/aws-vpc/`, `infra/modules/aws-iam-oidc/`, `infra/modules/aws-hygiene-janitor/`, `infra/modules/azure-vault-ui/`, and `app/lambda-janitor/handler.py`.
* **Verified AWS (`ap-south-1`) Outputs ($0.00/mo idle):**
  * VPC (`10.20.0.0/16`): `vpc-0c89e4ab31ed5e78a`
  * Public Subnets: `subnet-078512e1b4b7b1297`, `subnet-050e0f4cd9500566e` (`map_public_ip_on_launch = false`)
  * Private Subnets: `subnet-08966f7a3f9d90a42`, `subnet-0f0aafe45de49c2b4` (no NAT Gateway)
  * Free S3 Gateway VPC Endpoint: `vpce-0a7c39e34989731a2`
  * Baseline Security Groups: `demo_k3s` (`sg-06b112fba7f85667c`), `private_db` (`sg-07d1b819605197bdc`)
  * GitHub OIDC IAM Roles: `airgapvault-gha-plan-ro` (RO), `airgapvault-gha-demo-deployer` (`main` branch only)
  * DynamoDB Table (`PROVISIONED` 5 RCU / 5 WCU): `airgapvault-dr-audit`
  * Hygiene Janitor Lambda: `airgapvault-hygiene-janitor` (EventBridge daily `00:30 IST`)
  * SNS Alert Topic: `airgapvault-hygiene-alerts` (confirmed for `nashadpk02@gmail.com`)
* **Verified Azure (`centralindia`) Outputs ($0.00/mo idle):**
  * Resource Group: `rg-airgapvault-foundation` (RG Consumption Budget active)
  * Blob Vault Storage Account (`Standard_LRS`, `Hot`): `stairgapvaultckd4w1` / container `vault-backups` (unlocked 7-day immutability policy, `enable_worm_lock = false`)
  * User-Assigned Managed Identity (`Storage Blob Data Reader`): `e3932555-e316-427a-ac1b-a3823b4af3ac`
  * Azure Container App (Consumption, no Log Analytics workspace, `min_replicas = 0`, `0.25 vCPU / 0.5 GiB`): `https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io`

### Phase 2 — Containerized App, Backup Worker & Restore Verifier (`PASSED`)
* **Published Public GHCR Packages (`ghcr.io/nashadpk/`, `:v2.0.0` & `:latest`, 0 Critical Trivy CVEs):**
  * `ghcr.io/nashadpk/airgapvault-api-ui:v2.0.0`
  * `ghcr.io/nashadpk/airgapvault-backup-worker:v2.0.0`
  * `ghcr.io/nashadpk/airgapvault-restore-verifier:v2.0.0`
* **Cross-Cloud Wiring:** Read-only AWS Lambda Function URL (`airgapvault-audit-reader`) enforcing `X-Audit-Token` header auth, wired to `ca-airgapvault-ui`.

### Phase 3 — Layer 2 Ephemeral AWS Demo & Helm (`PASSED`)
* **Created Infrastructure & Helm Artifacts:**
  * `infra/modules/aws-demo-k3s/` — IMDSv2-hardened `t3.small` AL2023 EC2 (`http_tokens = "required"`, `hop_limit = 2`, SSM Session Manager, no SSH port 22, no Elastic IP), S3 Object Lock bucket in Governance mode (`enable_worm_lock = false`, `AES256`, TLS-only policy), least-privilege IAM Instance Profile, optional RDS (`enable_rds = false`).
  * `infra/02-aws-demo/` — Layer 2 root stack reading `01-foundation` HCP remote state.
  * `charts/airgapvault/` — Umbrella Helm chart (`postgres:17-alpine` seeded source DB, least-privilege RBAC, `backup-worker` CronJob, `restore-verifier` CronJob with native Kubernetes `postgres:17-alpine` sidecar `initContainer`, `values-demo.yaml`, `values-prod.yaml`).
  * `scripts/demo-up.sh` & `scripts/destroy.sh` — Full SSM-based bring-up (short-lived 2h Azure Blob SAS token + runtime `age` keypair via K8s `Secret`, never committed to Git) and pure AWS CLI Governance-retention teardown + zero-waste audit.
* **Phase 3 Verification Gate Evidence (2026-12-20):**
  * `backup-drill-1`: Dumped `airgapdemo` (`SHA-256: a0226623ddcaa37be4825227f39a64d7d71a60ece8ece072a310168e2e0c08bc`), encrypted with `age` (`4952 bytes`), uploaded to S3 (`airgapvault-demo-backups-bad9a32b`) and vaulted to Azure Blob (`backup-airgapdemo-20261220T130526Z.sql.age` + `.manifest.json`).
  * `restore-drill-2`: Downloaded from Azure Blob, verified ciphertext + plaintext SHA-256, decrypted with `age`, restored into native K8s `postgres:17-alpine` sidecar (`2 tables, 7 rows verified`), and logged `DR#VERIFY` (`VERIFIED`, `rto_seconds: 0.35`) to `airgapvault-dr-audit`.
  * Live `/api/overview` on `https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io` displayed both the new Azure Blob objects and the `VERIFIED` `DR#VERIFY` record (`0.35s` RTO).
  * `scripts/destroy.sh`: Purged Governance-locked S3 versions, destroyed `12` Layer 2 resources, and verified `0` unattached EBS volumes, `0` unassociated Elastic IPs, and `0` Layer 2 EC2 instances (`$0.00` idle).

---

## 2. Open Items / Guardrail Reminders
* Keep `infra/01-foundation/terraform.tfvars` strictly git-ignored (contains `azure_subscription_id`).
* Keep `enable_worm_lock = false` in dev/demo so `scripts/destroy.sh` always succeeds cleanly.
* `charts/airgapvault/values.yaml` uses `postgres:17-alpine` to match PostgreSQL 17 `pg_dump` inside `backup-worker`.
* `scripts/destroy.sh` uses pure AWS CLI + Bash (no `python3`) to avoid Windows 11 Microsoft Store alias issues.

---

## 3. Exact Next 3 Steps (Phase 4 — Monitoring-as-Code)
1. Start a Phase 4 **Plan Before Code** session for `infra/modules/grafana-observability/` (Terraform `grafana/grafana` provider) + Prometheus/Grafana Alloy remote-write wiring in `charts/airgapvault/`.
2. Provision the **AirGapVault DR SLA Dashboard** and **Corrupted Backup / Restore Failure Alert** in Grafana Cloud Free Tier via Terraform.
3. Run a live Phase 4 drill (including a simulated corrupted backup) to verify the live RTO graph renders and the real Grafana failure alert fires, then tear down Layer 2 back to `$0.00`.
