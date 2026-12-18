# PROJECT_SPEC.md — AirGapVault v2

> **Single Source of Truth:** All architecture, Terraform, Kubernetes, CI/CD, and AI-assisted coding sessions must strictly obey this specification. Do not deviate from locked regions, directory paths, or cost guardrails without explicit owner approval.

---

## 1. Mission & Core Differentiator
**AirGapVault v2** is a multi-cloud (**AWS + Microsoft Azure**) ransomware-resilient backup, automated disaster-recovery verification, and cloud cost-hygiene platform.

It solves the **"0" in the 3-2-1-1-0 backup rule** (*zero unverified recoveries*) across two isolated cloud identity planes (**AWS IAM** vs. **Microsoft Entra ID / Azure RBAC**):
1. Backs up a database running inside a private AWS VPC (`ap-south-1`), encrypts it client-side with `age`, writes to **Amazon S3** via a free **S3 Gateway VPC Endpoint**, and vaults an immutable copy into **Azure Blob Storage (`centralindia`)**.
2. Spins up an ephemeral **Kubernetes `Job`** pod that pulls the encrypted backup *back* from Azure Blob Storage, restores it into a throwaway PostgreSQL container, runs SQL row/schema checksum verification, and publishes live **RTO (Recovery Time Objective)** metrics to **Prometheus + Grafana Cloud**.
3. Runs an Always-Free **AWS Lambda Cost & Hygiene Janitor** (EventBridge → Lambda → SNS + DynamoDB) that detects unattached EBS volumes, unassociated Elastic IPs, and stale snapshots to enforce zero-waste cloud operations.

---

## 2. Locked Stack, Regions & Accounts (No Credit Card / Paid AWS)

| Component | Locked Choice | Region / Tier | Idle Monthly Cost |
| :--- | :--- | :--- | :--- |
| **Primary Cloud** | AWS (Upgraded Paid Plan) | `ap-south-1` (Mumbai) ONLY | **$0.00** (Layer 1) |
| **Secondary Cloud** | Microsoft Azure | `centralindia` (Pune) — Consumption / Free Tier | **$0.00** |
| **Observability** | Prometheus + **Grafana Cloud Free Tier** | Provisioned via `grafana/grafana` Terraform provider | **$0.00** |
| **Container Registry** | GitHub Container Registry (`ghcr.io`) | Public repo packages | **$0.00** |
| **IaC & Remote State** | Terraform (`>= 1.10`) + **HCP Terraform Free Tier** (fallback: S3 `use_lockfile = true`) | Cross-workspace remote state | **$0.00** |
| **Orchestration** | `k3s` on ephemeral EC2 (Demo) / EKS spec (CI-only Prod) + **Helm** | Single umbrella chart (`values-demo.yaml`, `values-prod.yaml`) | **$0.00 idle** |
| **CI/CD & Security** | GitHub Actions (**AWS OIDC + Azure OIDC**), `tflint`, **Checkov**, **Trivy**, **Infracost** | Free GitHub Actions minutes | **$0.00** |
| **Application** | Python (**FastAPI**) API + lightweight HTML/JS **Recovery Readiness UI** | Hosted 24/7 on **Azure Container Apps** (`min_replicas = 0`) | **$0.00** |

---

## 3. Hard Cost & Security Guardrails (STRICT BAN LIST)

Any code, Terraform block, or workflow introducing the following in **`01-foundation`** is **REJECTED**:
- **NO** Oracle Cloud (OCI) or Google Cloud (GCP) providers/resources (credit-card / deposit constraints).
- **NO** LocalStack dependencies in core architecture or CI (low priority; use live multi-cloud Terraform).
- **NO** always-on AWS compute, databases, or networking fees in `01-foundation`:
  - Zero EC2 instances, zero RDS instances, zero NAT Gateways, zero ALBs/NLBs, zero EKS control planes, zero Elastic IPs / Public IPv4 addresses.
- **NO** paid Azure add-ons in `01-foundation`:
  - **Azure Container Apps** MUST use the **Consumption** plan (`min_replicas = 0`, `0.25 vCPU / 0.5 GiB` — stays well inside the Always Free 180k vCPU-sec, 360k GiB-sec, 2M req/month grant).
  - Omit `log_analytics_workspace_id` / `logs_destination` on `azurerm_container_app_environment` (stream logs only; avoids Log Analytics ingestion costs).
  - **Azure Blob Storage** MUST use `Standard_LRS` + `Hot` access tier (5 GB LRS Hot + 20k reads + 10k writes/mo free for 12 months; <$0.05/mo thereafter for small demo backups).
  - **NO** Azure NAT Gateways, Azure Firewall, AKS clusters, or static Public IPv4 VMs in `01-foundation`.
- **NO** AWS KMS Customer-Managed Keys ($1.00/mo each) in `01-foundation` or `02-aws-demo` — use S3 default `AES256` + client-side `age` encryption (KMS CMK documented only in `03-prod-eks`).
- **NO** DynamoDB `PAY_PER_REQUEST` mode — strictly use `billing_mode = "PROVISIONED"` (`read_capacity = 5`, `write_capacity = 5`) to stay inside AWS Always Free (25 RCU / 25 WCU / 25 GB).
- **NO** locked permanent WORM policies in Dev/Demo (`enable_worm_lock = false` by default; use unlocked Azure Blob immutability / S3 Governance mode in demo so `terraform destroy` always succeeds cleanly).
- **NO** static long-lived AWS IAM or Azure Client Secret keys in GitHub Secrets — authenticate exclusively via **GitHub Actions OIDC** (AWS IAM OIDC + Azure Entra ID Federated Credentials).
- **MANDATORY** default tags on every AWS & Azure resource: `Project = "AirGapVault"`, `Environment`, `Layer`, `ManagedBy = "Terraform"`, `Owner = "Nashad"`.

---

## 4. Three-Layer Terraform Architecture

| Layer | Path | Contents | Lifecycle | Expected Cost |
| :--- | :--- | :--- | :--- | :--- |
| **Layer 1: Persistent Foundation** | `infra/01-foundation/` | **AWS (`ap-south-1`):** VPC (`10.20.0.0/16`), 2x Public + 2x Private Subnets, Route Tables, IGW, Security Groups, Free S3 Gateway VPC Endpoint, GitHub OIDC Provider + IAM Roles, DynamoDB (Provisioned 5/5), EventBridge + Lambda Hygiene Janitor + SNS, `$0.01` Zero-Spend AWS Budget.<br>**Azure (`centralindia`):** Resource Group, Storage Account (`Standard_LRS`) + Vault Container (Immutability Policy), Container Apps Environment + Container App (`min_replicas = 0` for 24/7 UI/API), User-Assigned Managed Identity, Azure Cost Budget.<br>**Grafana Cloud:** Terraform-managed DR SLA Dashboard + RTO/Failure Alerts. | **Always-On 24/7** | **$0.00 / month** |
| **Layer 2: Ephemeral AWS Demo** | `infra/02-aws-demo/` | Reads `01-foundation` remote state. Provisions 1x IMDSv2-hardened EC2 (`t3.small` or `t4g.micro`) running `k3s` + Helm + Prometheus remote-write, S3 Object Lock bucket (Governance mode), and PostgreSQL (containerized default; optional `enable_rds = true` for `db.t4g.micro`). | **On-Demand** via GitHub Actions + **00:00 IST auto-destroy kill-switch** | **~₹4–₹6 (~$0.05–$0.07) per 2-hr demo** ($0.00 idle) |
| **Layer 3: Production EKS Spec** | `infra/03-prod-eks/` | Full Multi-AZ AWS EKS, Managed Node Groups, NAT Gateway, ALB Ingress Controller, RDS Multi-AZ, KMS CMK, IRSA, Locked WORM retention. | **CI-Validated Only** (`validate`, `tflint`, `Checkov`, `Infracost`) — **NEVER applied** | **$0.00 / month** |

---

## 5. Locked Repository Directory Contract

```text
airgapvault/
├── PROJECT_SPEC.md                     # This file (locked architectural rules)
├── HANDOFF.md                          # Updated at the end of every phase
├── README.md                           # ADRs, architecture diagram, Infracost diff, 15-min demo guide
├── infra/
│   ├── 01-foundation/                  # Always-on $0/mo (AWS + Azure + Grafana Cloud)
│   ├── 02-aws-demo/                    # Ephemeral AWS compute (reads 01-foundation state)
│   ├── 03-prod-eks/                    # Production EKS spec (CI-validated & Infracost only)
│   └── modules/
│       ├── aws-vpc/                    # VPC, subnets, route tables, IGW, S3 Gateway Endpoint
│       ├── aws-iam-oidc/               # GitHub Actions OIDC + least-privilege roles
│       ├── aws-hygiene-janitor/        # EventBridge + Lambda + SNS + DynamoDB
│       ├── aws-demo-k3s/               # IMDSv2 EC2 + k3s bootstrap + optional RDS
│       ├── aws-prod-eks/               # Prod EKS + Multi-AZ RDS + KMS CMK
│       ├── azure-vault-ui/             # Azure RG, Blob Vault (LRS), Container Apps UI, RBAC
│       └── grafana-observability/      # Dashboards & alerts as code
├── app/
│   ├── api-ui/                         # FastAPI backend + Recovery Readiness web UI + Dockerfile
│   ├── backup-worker/                  # pg_dump + age encryption + AWS S3 / Azure Blob sync + Dockerfile
│   ├── restore-verifier/               # Ephemeral Postgres + SQL checksum + RTO exporter + Dockerfile
│   └── lambda-janitor/                 # Python Boto3 unused EBS/EIP/snapshot scanner
├── charts/
│   └── airgapvault/                    # Umbrella Helm chart (RBAC, Jobs, CronJob, values-demo/prod)
├── scripts/
│   ├── demo-up.sh                      # Local/CLI trigger wrapper for 02-aws-demo
│   └── destroy.sh                      # Safe teardown (empties demo objects + terraform destroy + EIP/EBS check)
└── .github/
    └── workflows/
        ├── ci-validate-security.yml    # terraform fmt/validate, tflint, Checkov, Trivy, Infracost PR diff
        ├── build-push-images.yml       # Docker build -> Trivy scan -> push to ghcr.io
        ├── demo-aws-up.yml             # Manual dispatch: apply 02-aws-demo + helm upgrade via OIDC
        ├── demo-aws-autodestroy.yml    # Nightly 00:00 IST (18:30 UTC) + manual destroy of 02-aws-demo
        └── drift-check.yml             # Weekly terraform plan -detailed-exitcode on 01-foundation
```

---

## 6. Phased Execution Roadmap (Strict Phase Gates)

> **Rule:** Only ONE phase may be `IN PROGRESS`. Do not start the next phase until the current phase's Verification Gate passes with real CLI output.

- [ ] **Phase 0 — Cloud & State Bootstrap (`IN PROGRESS`)**
  - Verify AWS `ap-south-1` has 0 running resources + `$0.01` Zero-Spend Budget active.
  - Activate Microsoft Azure Free Account (`centralindia`), install Azure CLI (`az`), register resource providers, and create an Azure Cost Budget.
  - Create Grafana Cloud Free Tier stack + HCP Terraform Free organization (`01-foundation`, `02-aws-demo` workspaces set to Execution Mode: Local).
  - **Gate:** `aws sts get-caller-identity`, `az account show`, `terraform login`, and `git push` succeed cleanly.
- [ ] **Phase 1 — Layer 1 Foundation (`infra/01-foundation`)**
  - Provision AWS VPC, S3 Gateway Endpoint, OIDC IAM, Provisioned DynamoDB, Lambda Hygiene Janitor + SNS, Azure Resource Group, Azure Blob Vault (`Standard_LRS`), and Azure Container Apps Environment.
  - **Gate:** `terraform apply` succeeds; Lambda janitor runs cleanly via test invoke; AWS Cost Explorer & Azure Cost Management show `$0.00`.
- [ ] **Phase 2 — Containerized App, Backup Worker & Restore Verifier (`app/`)**
  - Build `api-ui`, `backup-worker` (`age` + AWS S3 / Azure Blob SDK), and `restore-verifier` (SQL checksum + Prometheus `/metrics`).
  - Deploy `api-ui` to Azure Container Apps (`min_replicas = 0`, 24/7 live HTTPS URL showing DynamoDB history + `AWS Stack: Hibernated` status).
  - **Gate:** Live Azure Container Apps HTTPS URL loads; Docker images pass Trivy scan with zero Critical CVEs.
- [ ] **Phase 3 — Layer 2 Ephemeral AWS Demo & Helm (`infra/02-aws-demo` + `charts/airgapvault`)**
  - Provision EC2 `k3s` + S3 Object Lock inside Layer 1 VPC; deploy Helm chart with RBAC for spawning restore-verifier `Job` pods.
  - **Gate:** End-to-end live drill completes (AWS DB → S3 → Azure Blob → K8s restore pod → SQL checksum verified → RTO logged in DynamoDB) AND `scripts/destroy.sh` tears down Layer 2 cleanly with 0 leftover EBS/EIPs.
- [ ] **Phase 4 — Monitoring-as-Code (`grafana-observability`)**
  - Configure Prometheus remote-write from `k3s` to Grafana Cloud; provision DR SLA Dashboard + Corrupted Backup Failure Alert via Terraform.
  - **Gate:** Simulated corrupted backup fails checksum and fires a real Grafana alert; live RTO graph renders.
- [ ] **Phase 5 — CI/CD, Drift Detection & Prod EKS Benchmark (`.github/workflows/` + `infra/03-prod-eks`)**
  - Wire OIDC workflows (`ci-validate-security`, `build-push-images`, `demo-aws-up`, `demo-aws-autodestroy`, `drift-check`) and `03-prod-eks` Infracost comparison.
  - **Gate:** PR displays automated Checkov + Trivy + Infracost Demo-vs-Prod diff; `demo-aws-autodestroy` verified cleanly.
- [ ] **Phase 6 — Portfolio & Interview Packaging (`README.md`)**
  - Finalize Architecture Diagram, ADRs, failure-mode alert screenshot, Infracost screenshot, CV bullets, and 15-minute live demo script.

---

## 7. AI Collaboration & Anti-Drift Protocol

Every AI coding session on this repository **MUST** follow these three rules:
1. **Plan Before Code:** Before generating or editing any file, list (a) the exact file paths to be created/modified, (b) confirmation that zero banned/paid always-on AWS/Azure resources are introduced, and (c) wait for explicit `"go"` approval.
2. **Scope Lock:** Touch only files belonging to the currently `IN PROGRESS` phase. Never refactor unrelated phases unless explicitly asked.
3. **Mandatory Handoff:** At the end of every working session or phase gate, update `HANDOFF.md` with: completed artifacts, verified Terraform outputs/commands, open issues, and the exact next 3 steps.git add PROJECT_SPEC.md
git commit -m "docs: switch secondary cloud from GCP to Microsoft Azure in PROJECT_SPEC"
git push -u origin main