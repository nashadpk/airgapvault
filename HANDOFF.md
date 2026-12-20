# HANDOFF.md — AirGapVault v2

**Last Updated:** 2026-12-20
**Last Completed Phase:** Phase 4 — Monitoring-as-Code (`grafana-observability` + Prometheus Agent remote-write) (`PASSED`)
**Next Active Phase:** Phase 5 — CI/CD, Drift Detection & Prod EKS Benchmark (`.github/workflows/` + `infra/03-prod-eks`)

---

## 1. Completed & Verified State

### Phase 0 — Cloud & State Bootstrap (`PASSED`)
* **Repository:** `https://github.com/nashadpk/airgapvault.git` (`main`, local path `C:\AirGapVault`)
* **Windows CLIs Verified:** `git`, `terraform v1.17.3`, `aws-cli 2.37.9`, `az 2.94.1`, `gh 2.108.0`, `docker` (Docker Desktop + WSL 2)
* **AWS (`ap-south-1` Mumbai):** Paid plan account authenticated as `airgap-bootstrap-admin`; Phase 0 `$0.01` Zero-Spend Budget active.
* **Microsoft Azure (`centralindia` Pune):** `Azure subscription 1` authenticated via `az login`; resource providers registered.
* **HCP Terraform:** Organization `airgapvault`, workspaces `01-foundation` and `02-aws-demo` in **Local** execution mode with remote state sharing enabled.
* **Grafana Cloud:** Free stack provisioned with `glsa_` Service Account token (`Admin` role) and Prometheus `remote_write` credentials stored safely outside Git.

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

### Phase 4 — Monitoring-as-Code (`PASSED` 2026-12-20)
* **Created / Updated Artifacts:**
  * `infra/modules/grafana-observability/` — Terraform `grafana/grafana` (`~> 3.18`) module provisioning the `AirGapVault` folder, **AirGapVault DR SLA & Restore Verification** dashboard (`dashboards/dr-sla-dashboard.json` tracking all 5 `restore-verifier` Prometheus metrics), email contact point (`nashadpk02@gmail.com`), notification routing policy, and `AirGapVault DR Alerts` rule group (**Corrupted Backup or Restore Failure** + **High RTO SLA Breach** with `no_data_state = "OK"` for zero false alerts during Layer 2 hibernation).
  * `infra/01-foundation/` — Wired `grafana/grafana` provider and `module "grafana_observability"` gated by `var.enable_grafana` (`5 added, 0 changed, 0 destroyed`; Layer 1 remains `$0.00/mo` idle).
  * `charts/airgapvault/` — Added lightweight `prom/prometheus:v2.55.1` Agent Mode (`templates/prometheus-agent.yaml`, `--enable-feature=agent`, namespace-scoped pod SD, `remote_write` credentials mounted read-only from runtime K8s `Secret`), added `prometheus.io/*` scrape annotations to `templates/restore-verifier-job.yaml`, and set `metricsServeSeconds: 45` in `values-demo.yaml`.
  * `scripts/demo-up.sh` — Added optional runtime `airgapvault-grafana-remote-write` K8s `Secret` + Helm flag wiring, stripped Windows CRLF (`\r`) from CLI captures, removed `python3` dependency in favor of pure Bash base64 SSM payload, and added automatic SSM stdout/stderr dump on deploy failure.
* **Phase 4 Verification Gate Evidence (2026-12-20):**
  * **Grafana Cloud Dashboard:** Live at `https://cordialjuniper2040.grafana.net/d/airgapvault-dr-sla/airgapvault-dr-sla-and-restore-verification`.
  * **Normal Drill (`backup-drill-1` → `restore-drill-1`):** Verified live RTO graph and `VERIFIED`/`VALID` panels populated via Prometheus Agent remote-write from `k3s`.
  * **Corrupted Backup Drill (`restore-drill-corrupt-2`):** Uploaded tampered `backup-corrupt-drill.sql.age` + `.manifest.json` to `stairgapvaultckd4w1/vault-backups`; verifier caught `Ciphertext SHA-256 mismatch!`, logged `FAILED` to `airgapvault-dr-audit`, held `/metrics` open for 45s, and fired the real **AirGapVault Corrupted Backup or Restore Failure** (`severity=critical`) email alert to `nashadpk02@gmail.com` (auto-resolved cleanly after pod exit via `no_data_state = "OK"`).
  * **Clean Teardown (`scripts/destroy.sh`):** Destroyed `12` Layer 2 resources with `0` unattached EBS volumes, `0` unassociated Elastic IPs, and `0` active Layer 2 EC2 instances (`$0.00` idle).

---

## 2. Open Items / Guardrail Reminders
* Keep `infra/01-foundation/terraform.tfvars` strictly git-ignored (contains `azure_subscription_id`, `grafana_url`, `grafana_auth`, and `grafana_prometheus_datasource_name`).
* Grafana Cloud Service Account issuing `glsa_` must have the **Admin** role so Terraform can read datasources and manage contact points / notification policies.
* Keep `enable_worm_lock = false` in dev/demo so `scripts/destroy.sh` always succeeds cleanly.
* `charts/airgapvault/values.yaml` uses `postgres:17-alpine` to match PostgreSQL 17 `pg_dump` inside `backup-worker`.
* Both `scripts/demo-up.sh` and `scripts/destroy.sh` use pure Bash + AWS CLI (no `python3`) and strip `\r` from Windows CLI outputs.

---

## 3. Exact Next 3 Steps (Phase 5 — CI/CD, Drift Detection & Prod EKS Benchmark)
1. Start a fresh Phase 5 **Plan Before Code** session for `infra/modules/aws-prod-eks/`, `infra/03-prod-eks/` (CI-validated & Infracost-only, never applied), and `.github/workflows/` (`ci-validate-security.yml`, `build-push-images.yml`, `demo-aws-up.yml`, `demo-aws-autodestroy.yml`, `drift-check.yml`).
2. Configure GitHub Actions OIDC repository variables/secrets (AWS OIDC role ARNs + Azure Federated Credential / Infracost API key — zero static IAM keys).
3. Open a test PR to verify automated `terraform fmt/validate`, `tflint`, **Checkov**, **Trivy**, and **Infracost** Demo-vs-Prod cost diff, and verify `demo-aws-autodestroy.yml` runs cleanly.
