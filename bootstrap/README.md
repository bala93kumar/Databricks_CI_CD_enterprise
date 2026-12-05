# Bootstrap Guide (One-Time Manual Setup)

Before running any CI/CD pipelines, a Subscription Owner must run the one-time bootstrap to create:

1. **Isolated Terraform State Storage** (`rg-dbx-platform-tfstate` / `tfstate` container) — completely separate from `dev` and `prod` workload resource groups.
2. **Platform Terraform Service Principal (`sp-dbx-platform-terraform`)** — authenticates via **GitHub OIDC** (zero long-lived client secrets).

## Steps

1. Log in to Azure CLI:
   ```powershell
   az login
   az account show
   ```
2. Run the bootstrap script:
   ```powershell
   .\bootstrap\bootstrap.ps1 -GitHubOrg "<your-github-org-or-username>"
   ```
3. Copy the printed values into **GitHub → Settings → Secrets and variables → Actions**:
   - **Secrets:** `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `DATABRICKS_ACCOUNT_ID`
   - **Variables:** `TFSTATE_RG`, `TFSTATE_SA`, `TFSTATE_CONTAINER`
   - **Optional (Admin PR Bot):** `ADMIN_APP_ID` + `ADMIN_APP_PRIVATE_KEY` (GitHub App used by Admin/IssueOps to raise PRs that trigger CI checks)
4. **Databricks Account Console:**
   - Open `https://accounts.azuredatabricks.net` → **User management → Service principals** → Add `sp-dbx-platform-terraform` and grant **Account Admin**.
5. **GitHub Branch Protection & Environments:**
   - Protect `main`: require PR + `.github/CODEOWNERS` manager approval + passing `terraform-plan` check.
   - Create GitHub Environments `dev` and `prod`; add **Required Reviewers** (Managers) to `prod`.
