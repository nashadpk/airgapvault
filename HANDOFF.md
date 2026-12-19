# HANDOFF.md — AirGapVault v2

**Last Updated:** 2026-12-19  
**Last Completed Phase:** Phase 0 — Cloud & State Bootstrap (`PASSED`)  
**Next Active Phase:** Phase 1 — Layer 1 Foundation (`infra/01-foundation`)

---

## 1. Completed & Verified State
* **Repository:** `https://github.com/nashadpk/airgapvault.git` (`main`, local path `C:\AirGapVault`)
* **Root Files Committed:** `PROJECT_SPEC.md` (AWS + Azure architecture), `.gitignore`, `.gitattributes` (LF enforcement)
* **Windows CLIs Verified:** `git`, `terraform v1.17.3`, `aws-cli 2.37.9`, `az 2.94.1`, `gh 2.108.0`
* **AWS (`ap-south-1` Mumbai):** Paid plan account verified clean; local CLI authenticated as `airgap-bootstrap-admin` (no stray `AWS_*` env vars).
* **Microsoft Azure (`centralindia` Pune):** `Azure subscription 1` enabled and authenticated via `az login`; resource providers registered (`Microsoft.Storage`, `Microsoft.App`, `Microsoft.ManagedIdentity`, `Microsoft.Consumption`).
* **HCP Terraform:** Organization `airgapvault` (user `nashadpk`), workspaces `01-foundation` and `02-aws-demo` configured in **Local** execution mode with remote state sharing enabled; `terraform login` verified.
* **Grafana Cloud:** Free stack provisioned (14-day trial auto-downgrading to Forever Free) with `glsa_` Service Account token stored safely outside Git. Wiring deferred to **Phase 4**.
* **Alert Email:** `nashadpk02@gmail.com`

---

## 2. Open Items / Guardrail Reminders
* Confirm `terraform.tfvars` remains git-ignored when generating `infra/01-foundation/terraform.tfvars` locally (inject `azure_subscription_id` from `az account show --query id -o tsv`).
* Ensure Layer 1 (`01-foundation`) introduces **zero** always-on paid AWS or Azure resources (no EC2, RDS, NAT Gateway, EIP, KMS CMK, or Azure Log Analytics workspace; DynamoDB strictly `PROVISIONED` 5/5; Azure Container App `min_replicas = 0`).

---

## 3. Exact Next 3 Steps (Phase 1)
1. Review and approve the **Plan Before Code** file list and $0-cost audit for `infra/01-foundation` (`aws-vpc`, `aws-iam-oidc`, `aws-hygiene-janitor`, `azure-vault-ui`, and `app/lambda-janitor/handler.py`).
2. Create the files, run `terraform init`, `terraform validate`, `terraform plan`, and `terraform apply` inside `infra/01-foundation`.
3. Pass the **Phase 1 Verification Gate**: confirm SNS email subscription, test-invoke `airgapvault-hygiene-janitor` Lambda, verify live Azure Container App HTTPS URL, and confirm `$0.00` billing across AWS and Azure.