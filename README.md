# AirGapVault

Multi-Cloud Ransomware-Resilient Backup, Automated DR Verification & Zero-Waste FinOps Platform

> AWS (`ap-south-1` Mumbai) + Microsoft Azure (`centralindia` Pune) | Terraform `>= 1.10` | `k3s` / EKS + Helm | Grafana Cloud | `$0.00/mo` idle cost

AirGapVault goes after the "0" in the 3-2-1-1-0 backup rule (zero unverified recoveries) across two isolated cloud identity planes, AWS IAM and Microsoft Entra ID. It takes client-side encrypted database backups from AWS (`ap-south-1` Mumbai) and stores them in an immutable Azure Blob Storage vault (`centralindia` Pune). It then proves each backup is recoverable by restoring it inside an ephemeral Kubernetes `Job` pod, and exports live RTO (Recovery Time Objective) metrics to Grafana Cloud. A three-layer Terraform architecture and a nightly OIDC kill-switch keep idle spend at `$0.00/mo`.

### Live endpoints and CI proof
| Resource | URL | Status / Cost |
| :--- | :--- | :--- |
| 24/7 Recovery Readiness UI *(Azure Container Apps)* | [ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io](https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io) | Always-On (`min_replicas = 0`, `$0.00/mo`) |
| Live DR SLA Dashboard *(Grafana Cloud)* | [AirGapVault DR SLA & Restore Verification](https://cordialjuniper2040.grafana.net/d/airgapvault-dr-sla/airgapvault-dr-sla-and-restore-verification) | Terraform-managed (`grafana/grafana`) |
| PR #1 Security & FinOps Gate *(GitHub Actions)* | [github.com/nashadpk/airgapvault/pull/1](https://github.com/nashadpk/airgapvault/pull/1) | `7/7` checks passed (Checkov, Trivy `v0.36.0`, Infracost) |

## Why AirGapVault?

Most backup pipelines break in one of two ways during a real ransomware or account-compromise incident:

1. Shared blast radius. Backups sit in the same cloud account or IAM identity plane as production workloads, so an attacker who compromises AWS IAM can delete or tamper with snapshots in minutes.
2. Schrödinger's backups. Teams assume a `200 OK` upload means the backup is recoverable, then find corrupted archives, missing schemas, or broken encryption keys in the middle of an outage.

AirGapVault addresses both:

* Two isolated identity planes. Production workloads run in AWS (`ap-south-1`). The immutable recovery vault and the 24/7 Readiness UI run in Microsoft Azure (`centralindia`) under Microsoft Entra ID / Azure RBAC.
* Automated proof of recovery. An ephemeral Kubernetes `restore-verifier` pod pulls every backup back from Azure Blob Storage, decrypts it with `age`, and checks SHA-256 ciphertext integrity. It restores the data into a throwaway `postgres:17-alpine` sidecar and runs SQL row/schema assertions. The exact RTO is recorded in DynamoDB and Grafana Cloud.

## Multi-cloud architecture

![AirGapVault Multi-Cloud Architecture](docs/images/architecture-diagram.svg)

<details>
<summary>View interactive Mermaid diagram</summary>

```mermaid
flowchart TB
    subgraph GHA["GitHub Actions CI/CD (Keyless OIDC)"]
        CI["CI Gate: fmt/validate, tflint, Checkov, Trivy v0.36.0, Infracost"]
        IMG["GHCR Public Images (ghcr.io/nashadpk/*)"]
        KILL["Nightly 00:00 IST Auto-Destroy & Weekly Drift Check"]
    end

    subgraph AWS["AWS ap-south-1 (Mumbai) — AWS IAM Identity Plane"]
        subgraph L1_AWS["Layer 1: Persistent Foundation ($0.00/mo)"]
            VPC["VPC 10.20.0.0/16 + Free S3 Gateway Endpoint"]
            OIDC["GitHub OIDC IAM Roles (Zero Static Keys)"]
            DDB["DynamoDB: airgapvault-dr-audit (Provisioned 5/5)"]
            JAN["EventBridge 00:30 IST -> Lambda Hygiene Janitor -> SNS"]
            READER["Read-Only Lambda Function URL (X-Audit-Token)"]
        end

        subgraph L2_AWS["Layer 2: Ephemeral Demo (~$0.05-$0.07 / 2-hr demo, $0.00 idle)"]
            EC2["IMDSv2 EC2 t3.small (k3s + Helm, SSM only, no SSH)"]
            PG["Source PostgreSQL 17"]
            BKP["CronJob: backup-worker (pg_dump + age)"]
            S3["S3 Object Lock Bucket (Governance, AES256, TLS-only)"]
            VER["CronJob: restore-verifier (SHA-256 + postgres:17-alpine sidecar)"]
            PROM["Prometheus Agent v2.55.1 (remote_write)"]
        end
    end

    subgraph AZURE["Microsoft Azure centralindia (Pune) — Entra ID Identity Plane ($0.00/mo)"]
        BLOB["Azure Blob Vault: stairgapvaultckd4w1/vault-backups (Standard_LRS, 7d Immutability)"]
        UAMI["User-Assigned Managed Identity (Storage Blob Data Reader)"]
        ACA["Azure Container Apps UI (Consumption, min_replicas = 0)"]
    end

    subgraph OBS["Grafana Cloud Free Tier ($0.00/mo)"]
        DASH["DR SLA & Restore Verification Dashboard"]
        ALERT["AirGapVault DR Alerts (Email on Corrupt/Failed Restore)"]
    end

    CI --> OIDC
    KILL --> OIDC
    IMG --> EC2
    IMG --> ACA

    PG --> BKP
    BKP -->|"Free S3 Gateway Endpoint"| S3
    BKP -->|"Short-lived 2h SAS Token"| BLOB
    BLOB -->|"Pull & Decrypt"| VER
    VER -->|"RTO & Checksum Status"| DDB
    VER --> PROM
    PROM -->|"remote_write"| DASH
    DASH --> ALERT

    UAMI --> BLOB
    ACA --> UAMI
    ACA -->|"HTTPS + X-Audit-Token"| READER
    READER --> DDB
```

</details>

## Architecture Decision Records (ADRs)

| ADR | Decision | Rationale & trade-offs |
| :--- | :--- | :--- |
| ADR-001 | Cross-cloud isolation (AWS IAM vs. Microsoft Entra ID) | One compromised IAM principal can't wipe both production workloads and the immutable backups. Cross-cloud read access for the UI is scoped to a read-only AWS Lambda Function URL (`X-Audit-Token`) and an Azure User-Assigned Managed Identity (`Storage Blob Data Reader`). |
| ADR-002 | 3-layer Terraform split (`01-foundation`, `02-aws-demo`, `03-prod-eks`) | Always-on networking, IAM OIDC, DynamoDB, the Azure Vault, and the UI stay live at `$0.00/mo`, while billable compute is isolated in an ephemeral Layer 2 (`k3s` on `t3.small`). A single umbrella Helm chart (`values-demo.yaml` / `values-prod.yaml`) keeps parity with the CI-benchmarked Multi-AZ EKS production spec (`03-prod-eks`) at `>99%` lower cost. |
| ADR-003 | Client-side `age` encryption + S3 `AES256` (demo) vs. KMS CMK (prod) | Skips the `$1.00/mo` per AWS KMS Customer-Managed Key in dev/demo, and the data is still encrypted end to end before it leaves the pod. KMS CMK and locked `COMPLIANCE` WORM retention stay codified and CI-validated in `infra/03-prod-eks/`. |
| ADR-004 | 24/7 UI on Azure Container Apps (`min_replicas = 0`) | Consumption-tier scale-to-zero (`0.25 vCPU / 0.5 GiB`, Log Analytics omitted) keeps a live HTTPS portfolio dashboard online 24/7 within Azure's Always-Free grant, even while the AWS compute layer is fully destroyed. |
| ADR-005 | Keyless GitHub Actions OIDC with immutable subject claims | No long-lived AWS access keys in GitHub Secrets. IAM trust policies are locked to GitHub's July 2026 immutable subject format (`repo:nashadpk@46085508/airgapvault@1502103995:...`), with read-only plan roles separated from `main`-only deploy/destroy roles. |

## Three-layer FinOps cost benchmark

Infracost ran on [PR #1](https://github.com/nashadpk/airgapvault/pull/1) (`ap-south-1` Mumbai + `centralindia` Pune) and produced these numbers:

| Terraform layer | Purpose & contents | Lifecycle | Infracost 24/7 estimate | Actual spend |
| :--- | :--- | :--- | ---: | ---: |
| `infra/01-foundation` | AWS VPC, Free S3 Gateway Endpoint, GitHub OIDC IAM, Provisioned DynamoDB (5/5), Lambda Hygiene Janitor + SNS, `$0.01` AWS Budget, Azure Blob Vault (`Standard_LRS`), Azure Container Apps UI (`min_replicas = 0`), Grafana Cloud Dashboards & Alerts | Always-On 24/7 | `$0.00/mo` | `$0.00/mo` |
| `infra/02-aws-demo` | IMDSv2 `t3.small` EC2 running `k3s` + Helm + Prometheus Agent, S3 Object Lock bucket (Governance mode), PostgreSQL 17 | On-Demand + Nightly `00:00 IST` OIDC Kill-Switch | `~$18.00/mo` | `~$0.05 to $0.07` per 2-hr demo (`$0.00` idle) |
| `infra/03-prod-eks` | Multi-AZ EKS + Managed Node Group (`t3.medium`), 2x NAT Gateways, Private ALB, Multi-AZ RDS PostgreSQL 17 (`db.t4g.medium`), KMS CMK, IRSA, S3 `COMPLIANCE` WORM | CI-Validated & Infracost-Only (never applied) | `$395.85/mo` *(exact: `$395.845/mo`)* | `$0.00/mo` (`>99%` FinOps savings) |

## Security, compliance and CI/CD

| Control domain | Implementation | Evidence |
| :--- | :--- | :--- |
| Keyless CI/CD auth | GitHub Actions OIDC (`airgapvault-gha-plan-ro` RO, `airgapvault-gha-demo-deployer` `main`-only) | Immutable subject `nashadpk@46085508/airgapvault@1502103995`, and zero static AWS/Azure keys in GitHub Secrets |
| IaC & container scanning | `terraform fmt/validate`, `tflint`, Checkov, Trivy `v0.36.0` (IaC + all 3 GHCR container images) | PR #1 passed `7/7` checks with 0 CRITICAL CVEs and 0 CRITICAL misconfigurations |
| Compute & network hardening | IMDSv2 enforced (`http_tokens = "required"`, `hop_limit = 2`), AWS SSM Session Manager (zero SSH port 22), `map_public_ip_on_launch = false`, Free S3 Gateway VPC Endpoint, TLS-only S3 policy | Checked in `infra/modules/aws-demo-k3s/` and `infra/modules/aws-vpc/` |
| Zero-waste enforcement | Nightly `00:00 IST` (`demo-aws-autodestroy.yml`), daily `00:30 IST` AWS Lambda Hygiene Janitor (`airgapvault-hygiene-janitor`), weekly `drift-check.yml`, `$0.01` AWS Budget | Keyless OIDC auto-destroy Run `50653407473` finished in 28s with `0` unattached EBS volumes, `0` unassociated EIPs, and `0` active Layer 2 EC2s |

## Failure-mode testing

I tested AirGapVault against both healthy and adversarial restore scenarios before tearing down Layer 2:

1. Healthy end-to-end DR drill (`PASSED`):
   * `backup-worker` ran `pg_dump`, encrypted the payload with `age`, uploaded it to S3 Object Lock and Azure Blob Storage (`vault-backups`), and wrote the expected SHA-256 digest.
   * `restore-verifier` pulled the encrypted object from Azure Blob Storage and validated the SHA-256 checksum. It decrypted and restored into an ephemeral `postgres:17-alpine` sidecar `initContainer`, passed the SQL row/schema checks, recorded the RTO in DynamoDB, and shipped metrics through Prometheus Agent (`remote_write`) to Grafana Cloud.
2. Simulated corrupted backup drill (`restore-drill-corrupt-2`, `PASSED`):
   * I uploaded a tampered ciphertext blob to simulate bit-rot or storage-level corruption.
   * `restore-verifier` caught `Ciphertext SHA-256 mismatch!` and failed the Kubernetes verification job cleanly, with no partial restore attempted. It exported the failure state to Grafana Cloud, which sent a real critical email alert through the Terraform-managed `AirGapVault DR Alerts` rule group.

## Screenshots

### 1. Always-on Azure Container Apps Recovery Readiness UI (`$0.00/mo`)
![Azure Container Apps Recovery Readiness UI](docs/images/azure-recovery-ui.png)

### 2. Grafana Cloud DR SLA & Restore Verification dashboard
![Grafana Cloud DR SLA Dashboard](docs/images/grafana-dr-sla-dashboard.jpg)

### 3. Infracost FinOps benchmark on PR #1 (`$395.85/mo` prod EKS vs. `$0.00` idle)
![Infracost PR #1 Cost Comparison](docs/images/infracost-pr1-diff.png)

<!-- Optional: uncomment once you add a screenshot of the corrupted-backup critical alert email
### 4. Corrupted backup drill: critical alert email (`Ciphertext SHA-256 mismatch!`)
![Grafana Corrupted Backup Critical Alert](docs/images/grafana-corrupt-alert.png)
-->

## Repository structure

```text
airgapvault/
├── PROJECT_SPEC.md                     # Locked architectural rules, regions & cost guardrails
├── HANDOFF.md                          # Phase-by-phase verified state & operational notes
├── README.md                           # Architecture, ADRs, FinOps benchmark & demo runbook
├── docs/images/                        # Architecture diagram & portfolio screenshots
├── infra/
│   ├── 01-foundation/                  # Layer 1: Always-on $0.00/mo (AWS + Azure + Grafana Cloud)
│   ├── 02-aws-demo/                    # Layer 2: Ephemeral AWS k3s demo (reads 01-foundation state)
│   ├── 03-prod-eks/                    # Layer 3: Prod Multi-AZ EKS spec (CI & Infracost only)
│   └── modules/
│       ├── aws-vpc/                    # VPC, subnets, route tables, IGW, Free S3 Gateway Endpoint
│       ├── aws-iam-oidc/               # Keyless GitHub OIDC provider & least-privilege IAM roles
│       ├── aws-hygiene-janitor/        # EventBridge + Lambda janitor + SNS + DynamoDB
│       ├── aws-demo-k3s/               # IMDSv2 EC2 + k3s + SSM + S3 Object Lock + optional RDS
│       ├── aws-prod-eks/               # Multi-AZ EKS + Multi-AZ RDS + KMS CMK + IRSA + WORM
│       ├── azure-vault-ui/             # Azure RG, Blob Vault (LRS), Container Apps UI, UAMI RBAC
│       └── grafana-observability/      # Terraform-managed Grafana Cloud dashboard & alert rules
├── app/
│   ├── api-ui/                         # FastAPI backend + Recovery Readiness HTML/JS UI
│   ├── backup-worker/                  # pg_dump + age encryption + AWS S3 / Azure Blob sync
│   ├── restore-verifier/               # Ephemeral Postgres restore + SHA-256/SQL check + RTO metrics
│   └── lambda-janitor/                 # Boto3 unused EBS/EIP/snapshot scanner & audit reader
├── charts/
│   └── airgapvault/                    # Umbrella Helm chart (RBAC, CronJobs, Prometheus Agent)
├── scripts/
│   ├── demo-up.sh                      # SSM-based Layer 2 bring-up (runtime age key + 2h SAS token)
│   └── destroy.sh                      # Safe teardown (clears Governance objects + zero-waste audit)
└── .github/
    └── workflows/
        ├── ci-validate-security.yml    # fmt/validate, tflint, Checkov, Trivy v0.36.0, Infracost diff
        ├── build-push-images.yml       # Matrix Docker build -> Trivy scan -> push to ghcr.io
        ├── demo-aws-up.yml             # Manual workflow_dispatch bring-up via keyless OIDC
        ├── demo-aws-autodestroy.yml    # Nightly 00:00 IST (18:30 UTC) + manual OIDC kill-switch
        └── drift-check.yml             # Weekly terraform plan -detailed-exitcode on 01-foundation
```

## Deploy & test in your own cloud accounts (Quickstart)

Anyone can fork or clone AirGapVault, supply their own AWS, Azure, Grafana Cloud, and HCP Terraform credentials, and run the full multi-cloud backup and restore-verification pipeline at `$0.00/mo` idle (`~$0.05 to $0.07` for a 2-hour live test).

### Prerequisites
* **Accounts (Free / Pay-as-you-go):** AWS account (`ap-south-1`), Microsoft Azure subscription (`centralindia`), HCP Terraform free account (or local Terraform state), and optional Grafana Cloud Free Tier stack.
* **Local CLIs:** `git`, `terraform >= 1.10`, `aws` CLI v2, `az` CLI, `gh` CLI (GitHub CLI), and Git Bash or WSL (on Windows 11).

### 1. Fork, clone, and point Terraform to your own state backend
```powershell
git clone https://github.com/<your-github-username>/airgapvault.git
cd airgapvault
```
Update the HCP Terraform organization name (`organization = "airgapvault"`) to your own HCP Terraform organization (with workspaces `01-foundation` and `02-aws-demo` set to **Local** execution mode and remote state sharing enabled) in:
* `infra/01-foundation/versions.tf`
* `infra/02-aws-demo/versions.tf`
* `infra/02-aws-demo/data.tf`

*(Alternatively, remove the `cloud {}` blocks to use local Terraform state or an S3 backend with `use_lockfile = true`.)*

### 2. Authenticate your CLIs
```powershell
aws configure          # Default region: ap-south-1
az login               # Select your target Azure subscription
terraform login        # Only needed if using HCP Terraform
```

### 3. Configure Layer 1 with your own credentials (`$0.00/mo`)
Copy the example variable file (the `.tfvars` copy is git-ignored) and fill in your own `azure_subscription_id`, `alert_email`, `github_repo`, and optional Grafana Cloud settings:

```powershell
Copy-Item infra\01-foundation\terraform.tfvars.example infra\01-foundation\terraform.tfvars
```

Deploy Layer 1 (always-on AWS VPC, OIDC IAM roles, DynamoDB, Lambda Hygiene Janitor, Azure Blob Vault, and 24/7 Azure Container Apps UI):

```powershell
terraform -chdir=infra/01-foundation init
terraform -chdir=infra/01-foundation apply
```

Note the outputs (`github_oidc_plan_role_arn`, `github_oidc_demo_deploy_role_arn`, and `azure_container_app_url`) — your own 24/7 Recovery Readiness UI is now live.

### 4. Configure your GitHub Actions variables & secrets (keyless OIDC)
In your fork's **Settings → Secrets and variables → Actions**, add:

| Type | Name | Value |
| :--- | :--- | :--- |
| Variable | `AWS_REGION` | `ap-south-1` |
| Variable | `AWS_OIDC_PLAN_ROLE_ARN` | `github_oidc_plan_role_arn` from Step 3 |
| Variable | `AWS_OIDC_DEMO_DEPLOY_ROLE_ARN` | `github_oidc_demo_deploy_role_arn` from Step 3 |
| Variable | `ALERT_EMAIL` | Your alert email address |
| Secret | `TF_API_TOKEN` | Your HCP Terraform API token |
| Secret | `INFRACOST_API_KEY` | *(Optional)* Free Infracost CLI key for PR cost diffs |
| Variables | `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` | *(Optional)* Entra ID OIDC app for running Helm SAS minting inside GitHub Actions |

### 5. Deploy Layer 2 and run an end-to-end backup & restore test
In Git Bash or WSL (optionally export your Grafana Cloud `remote_write` variables from `scripts/grafana-remote-write.example.sh` first):

```bash
bash scripts/demo-up.sh
```

Then follow **Minute 6 to 10** below to trigger `airgapvault-backup-worker` and `airgapvault-restore-verifier` over AWS SSM and watch the verified RTO appear in your Azure UI and Grafana Cloud dashboard.

### 6. Clean teardown (`$0.00/mo`)
```bash
# Tear down ephemeral Layer 2 compute & verify 0 orphaned EBS volumes / EIPs
bash scripts/destroy.sh

# Optional: remove Layer 1 completely when finished evaluating
terraform -chdir=infra/01-foundation destroy
```

## 15-minute live interview demo runbook (Windows 11 / PowerShell)

This is a timeboxed script for demoing the live multi-cloud setup in an interview. The whole run costs less than `$0.07`.

### Minute 0 to 2: always-on `$0.00` control plane and architecture
1. Open the live Recovery Readiness UI:
   `https://ca-airgapvault-ui.wittysky-9026b050.centralindia.azurecontainerapps.io`
2. Point out that it loads straight from Azure Container Apps (`min_replicas = 0`), shows historical DynamoDB DR audit records through the authenticated AWS Lambda Function URL, and shows the AWS compute stack hibernated at `$0.00/mo`.
3. Open the Grafana Cloud DR SLA Dashboard (`https://cordialjuniper2040.grafana.net/d/airgapvault-dr-sla/airgapvault-dr-sla-and-restore-verification`) to show the Terraform-managed observability.

### Minute 2 to 6: provision ephemeral Layer 2 (`infra/02-aws-demo`)
> **Note:** Run `./scripts/demo-up.sh` locally in Git Bash / WSL for the full end-to-end Terraform + 2-hour Azure Blob SAS + Helm deployment. Running `demo-aws-up.yml` in GitHub Actions provisions Layer 2 Terraform immediately, and also runs the Helm deployment automatically once the optional Azure OIDC repo variables (`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`) are configured.

```powershell
# Option A: Full local bring-up (Terraform + Azure SAS + Helm over SSM) in Git Bash / WSL
bash scripts/demo-up.sh

# Option B: Trigger keyless OIDC deployment on main via GitHub CLI
gh workflow run demo-aws-up.yml --ref main
gh run watch

# Verify the ephemeral EC2 instance is online via SSM (zero SSH port 22)
aws ec2 describe-instances `
  --region ap-south-1 `
  --filters "Name=tag:Project,Values=AirGapVault" "Name=instance-state-name,Values=running" `
  --query "Reservations[].Instances[].[InstanceId,InstanceType,State.Name]" `
  --output table
```

### Minute 6 to 10: live cross-cloud backup and Kubernetes restore verification
Connect over AWS SSM Session Manager (no bastion host, no SSH keys) and trigger a manual backup + restore drill:

```powershell
# Start an SSM session to the k3s node (replace <INSTANCE_ID> from the step above)
aws ssm start-session --region ap-south-1 --target <INSTANCE_ID>
```

Inside the SSM shell on the `k3s` node:
```bash
# 1. Trigger an on-demand backup (pg_dump -> age encrypt -> S3 + Azure Blob)
sudo kubectl -n airgapvault create job --from=cronjob/airgapvault-backup-worker manual-backup-demo
sudo kubectl -n airgapvault logs -f job/manual-backup-demo

# 2. Trigger an on-demand restore verification (pull from Azure -> SHA-256 -> Postgres sidecar -> RTO)
sudo kubectl -n airgapvault create job --from=cronjob/airgapvault-restore-verifier manual-restore-demo
sudo kubectl -n airgapvault logs -f job/manual-restore-demo
```

Refresh the Azure Recovery Readiness UI and the Grafana Cloud Dashboard to show the newly recorded RTO and verified checksum status.

### Minute 10 to 12: security, failure-mode and FinOps evidence
1. Open [PR #1](https://github.com/nashadpk/airgapvault/pull/1) and point to:
   * `7/7` green security gates (Checkov, Trivy `v0.36.0` with `0` CRITICAL CVEs/misconfigs).
   * The automated Infracost comment, which compares the `$0.00/mo` foundation and `~$0.05 to $0.07` ephemeral demo against the `$395.85/mo` Multi-AZ EKS benchmark (`>99%` FinOps savings).
2. Walk through the corrupted backup drill (`Ciphertext SHA-256 mismatch!`) and the Grafana critical alert email it triggered.

### Minute 12 to 15: zero-waste teardown via the keyless OIDC kill-switch
Tear down Layer 2 live and confirm no billable AWS resources are left:

```powershell
# Trigger keyless OIDC auto-destroy workflow (same kill-switch that runs nightly at 00:00 IST)
gh workflow run demo-aws-autodestroy.yml --ref main
gh run watch

# Independent zero-waste verification in ap-south-1
aws ec2 describe-volumes --region ap-south-1 --filters "Name=status,Values=available" --query "Volumes[].VolumeId"
aws ec2 describe-addresses --region ap-south-1 --query "Addresses[?AssociationId==null].AllocationId"
```

Both checks should return `[]`. Idle cost is back to `$0.00/mo`, and the Azure Container Apps UI stays live 24/7.
