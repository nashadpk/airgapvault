# HANDOFF.md — AirGapVault v2

**Last Updated:** 2026-12-20
**Last Completed Phase:** Phase 6 — Portfolio & Interview Packaging (`README.md`) (`PASSED`)
**Next Active Phase:** Project Complete (Portfolio-Ready — Optional Screenshot Commits & Live Interview Demos)

---

## 1. Completed & Verified State

### Phase 0 — Cloud & State Bootstrap (`PASSED`)
* **Repository:** `https://github.com/nashadpk/airgapvault.git` (`main`, local path `C:\AirGapVault`)
* **Windows CLIs Verified:** `git`, `terraform v1.17.3`, `aws-cli 2.37.9`, `az 2.94.1`, `gh 2.108.0`, `infracost 0.10.54`, `docker` (Docker Desktop + WSL 2)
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
  * GitHub OIDC IAM Roles (updated for GitHub's July 2026 immutable OIDC subject `nashadpk@46085508/airgapvault@1502103995`): `airgapvault-gha-plan-ro` (RO), `airgapvault-gha-demo-deployer` (`main` branch only)
  * DynamoDB Table (`PROVISIONED` 5 RCU / 5 WCU): `airgapvault-dr-audit`
  * Hygiene Janitor Lambda: `airgapvault-hygiene-janitor` (EventBridge daily `00:30 IST`)
  * SNS Alert Topic: `airgapvault-hygiene-alerts` (confirmed for owner alert email)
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
  * `infra/modules/grafana-observability/` — Terraform `grafana/grafana` (`~> 3.18`) module provisioning the `AirGapVault` folder, **AirGapVault DR SLA & Restore Verification** dashboard (`dashboards/dr-sla-dashboard.json`), email contact point (configured via `alert_email`), notification routing policy, and `AirGapVault DR Alerts` rule group (`no_data_state = "OK"`).
  * `charts/airgapvault/` — Lightweight `prom/prometheus:v2.55.1` Agent Mode (`templates/prometheus-agent.yaml`) with `remote_write` to Grafana Cloud.
* **Verified Evidence:** Live Grafana Cloud dashboard, normal RTO drill, and simulated corrupted backup drill (`restore-drill-corrupt-2`) firing a real critical email alert; Layer 2 destroyed cleanly (`$0.00` idle).

### Phase 5 — CI/CD, Drift Detection & Prod EKS Benchmark (`PASSED` 2026-12-20)
* **Created Infrastructure & CI/CD Artifacts:**
  * `infra/modules/aws-prod-eks/` & `infra/03-prod-eks/` — CI-validated & Infracost-benchmarked **ONLY** (never applied, `$0.00/mo` actual spend): Multi-AZ EKS + Managed Node Group (`t3.medium`, IMDSv2 + KMS EBS), 2x NAT Gateways, private ALB, Multi-AZ RDS PostgreSQL 17 (`db.t4g.medium`, Secrets Manager password, KMS CMK), IRSA roles, and S3 Object Lock in `COMPLIANCE` WORM mode (`enable_worm_lock = true`).
  * `.github/workflows/ci-validate-security.yml` — `terraform fmt/validate`, `tflint`, Checkov, Trivy (`v0.36.0`, zero CRITICAL enforced), and automated Infracost Demo-vs-Prod PR comment.
  * `.github/workflows/build-push-images.yml` — Matrix Docker build → Trivy scan (zero CRITICAL CVEs) → push to `ghcr.io/nashadpk/` via `GITHUB_TOKEN`.
  * `.github/workflows/demo-aws-up.yml` — Manual `workflow_dispatch` on `main` using keyless AWS OIDC (`airgapvault-gha-demo-deployer`) + optional Azure OIDC.
  * `.github/workflows/demo-aws-autodestroy.yml` — Nightly `00:00 IST` (`30 18 * * *` UTC) + manual `workflow_dispatch` OIDC kill-switch running `scripts/destroy.sh`.
  * `.github/workflows/drift-check.yml` — Weekly (`09:00 IST` Mondays) `terraform plan -detailed-exitcode` on `infra/01-foundation` using read-only AWS OIDC (`airgapvault-gha-plan-ro`).
* **Configured GitHub Actions Variables & Secrets (Zero Static Cloud Keys):**
  * Variables: `AWS_REGION`, `AWS_OIDC_PLAN_ROLE_ARN`, `AWS_OIDC_DEMO_DEPLOY_ROLE_ARN`, `ALERT_EMAIL`.
  * Secrets: `TF_API_TOKEN` (HCP Terraform API token), `INFRACOST_API_KEY` (free Infracost CLI key).
* **Phase 5 Verification Gate Evidence (2026-12-20):**
  * **PR #1 (`https://github.com/nashadpk/airgapvault/pull/1`, merged to `main` at `862df0c`):** All `7/7` checks passed (`Terraform Format, Validate & TFLint`, `Checkov`, `Trivy IaC`, all 3 Docker `Build & Trivy Scan` jobs, and `Infracost`).
  * **Live Infracost PR Benchmark (`ap-south-1`):** `infra/01-foundation` = **`$0.00/mo`**, `infra/02-aws-demo` = `~$18/mo` 24/7 (`~$0.05–$0.07` per 2-hr demo / `$0.00` idle), `infra/03-prod-eks` = **`$395.845/mo`** estimated 24/7 (**>99% FinOps savings**, `$0.00` actual EKS spend).
  * **Keyless OIDC Auto-Destroy Verified (Run `50653407473`, 28s):** After updating `infra/01-foundation/variables.tf` (`github_repo = "nashadpk@46085508/airgapvault@1502103995"`, `0 added, 2 changed, 0 destroyed`), `demo-aws-autodestroy.yml` assumed `airgapvault-gha-demo-deployer` via OIDC, ran `scripts/destroy.sh`, and passed with `0` unattached EBS volumes, `0` unassociated EIPs, and `0` active Layer 2 EC2s (`$0.00` idle).

### Phase 6 — Portfolio & Interview Packaging (`PASSED` 2026-12-20)
* **Created / Updated Artifacts (`$0.00` cloud cost — documentation-only phase):**
  * `README.md` — Portfolio-grade showcase with live Azure UI & Grafana Cloud dashboard links, standalone vector architecture diagram (`docs/images/architecture-diagram.svg`) + collapsible Mermaid source, 5 ADRs, 3-layer Infracost FinOps benchmark (`$0.00` idle vs. `$395.85/mo` Prod EKS), security/OIDC table, corrupted-backup failure-mode evidence (`Ciphertext SHA-256 mismatch!`), self-service **Deploy & test in your own cloud accounts** Quickstart, and a 15-minute PowerShell live interview demo runbook.
  * `docs/images/architecture-diagram.svg` & `docs/images/.gitkeep` — Standalone multi-cloud vector architecture diagram and screenshot directory.
  * **Self-Service Portability & Privacy Cleanup:** Added `infra/01-foundation/terraform.tfvars.example`, `infra/02-aws-demo/terraform.tfvars.example`, and `scripts/grafana-remote-write.example.sh`; removed hardcoded AWS Account ID and email fallbacks from `.github/workflows/` and `infra/03-prod-eks/variables.tf`; cleared hardcoded storage account default in `charts/airgapvault/values.yaml`; redacted personal email from `HANDOFF.md`.
  * `PROJECT_SPEC.md` & `HANDOFF.md` — Marked Phase 6 `PASSED` and finalized project handoff.
* **CV Packaging:** Tailored Cloud/DevOps resume bullet points delivered grounded in verified AirGapVault metrics.

---

## 2. Open Items / Guardrail Reminders
* Keep `infra/01-foundation/terraform.tfvars` strictly git-ignored (contains `azure_subscription_id`, `grafana_url`, `grafana_auth`, and `grafana_prometheus_datasource_name`).
* GitHub repositories created after July 15, 2026 emit immutable OIDC subject claims (`repo:nashadpk@46085508/airgapvault@1502103995:...`); keep `github_repo` in `infra/01-foundation/variables.tf` pinned to this immutable ID format.
* Keep `aquasecurity/trivy-action` pinned to `v`-prefixed post-incident releases (`v0.36.0`+).
* Keep `enable_worm_lock = false` in dev/demo; `enable_worm_lock = true` and KMS CMK belong strictly inside `infra/03-prod-eks/` (never applied).
* Optional: If you want `demo-aws-up.yml` to also mint the 2h Azure Blob SAS token in CI (and `drift-check.yml` to refresh Azure resources), add an Entra ID App Registration with a GitHub OIDC Federated Credential and set `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, and `AZURE_SUBSCRIPTION_ID` as GitHub repository variables.

---

## 3. Exact Next 3 Steps (Post-Completion Polish)
1. Capture and drop the 4 PNG screenshots into `docs/images/` (`azure-recovery-ui.png`, `grafana-dr-sla-dashboard.png`, `grafana-corrupt-alert.png`, `infracost-pr1-diff.png`) so they render inline in `README.md`.
2. Commit and push Phase 6 (`README.md`, `docs/images/`, `HANDOFF.md`, `PROJECT_SPEC.md`) to `main` and verify the Mermaid diagram and tables render cleanly on GitHub.
3. Add the verified AirGapVault v2 bullet points and live Azure Container Apps UI URL to your CV and LinkedIn profile.
