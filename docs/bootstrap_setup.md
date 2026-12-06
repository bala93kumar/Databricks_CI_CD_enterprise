# Bootstrap Setup Guide: Lab / Normal vs. Enterprise / Bank Systems

This guide explains how one-time bootstrapping works for **Zero-Standby Lab/PoC** setups versus **Regulated Enterprise / Banking** environments, and how **Azure Cloud Shell** connects to GitHub/GitLab in each.

---

## 1. Normal / Lab Setup vs. Enterprise / Bank Comparison

| Aspect | Normal / Lab Setup (Our ₹0 Default) | Enterprise / Bank System (e.g., ADIA) |
| :--- | :--- | :--- |
| **Where Bootstrap Runs** | **Azure Cloud Shell** (public, *"No storage account required"*, VNet unchecked) or local PowerShell | **Core Landing Zone Pipeline** or **VNet-Injected Cloud Shell** (*"Use an existing private virtual network"* checked) |
| **Git Repository** | `github.com` (public or private repo) | Private **Self-Hosted GitLab / GitHub Enterprise** inside the bank's private VNet |
| **How Cloud Shell Reaches Git** | Direct HTTPS `git clone` over internet | Injected into a **delegated VNet subnet** so Cloud Shell reaches internal GitLab over private IPs |
| **CI/CD Runner** | GitHub-hosted `ubuntu-latest` | **Self-Hosted GitLab / GitHub Runners** sitting inside the bank's Hub/Spoke VNet |
| **Auth to Azure** | **GitHub OIDC** (`azure/login@v2`, 0 passwords) | **GitLab OIDC (`id_tokens`)** or Runner **Managed Identity** (0 passwords) |
| **Federated Credentials** | Created in Entra ID (`pull_request`, `main`, `dev`, `prod`); **never copied as a secret** | Same — trust rule stored in Entra ID pointing to internal GitLab/GitHub issuer |
| **State Storage** | Isolated `rg-dbx-platform-tfstate` (`Standard_LRS`, versioning ON) | Isolated management subscription `tfstate` (`Standard_GRS`/`ZRS`, Private Endpoint ON) |

---

## 2. Step-by-Step: Running Bootstrap in Azure Cloud Shell (Zero Local CLI)

1. Open **Azure Cloud Shell** (`https://shell.azure.com` or the `>_` icon in Azure Portal) and choose **PowerShell**.
2. In the **Getting started** dialog:
   - Keep **No storage account required** selected *(₹0 cost)*.
   - Select Subscription: **`dbx_demo_subscription`**.
   - Leave **Use an existing private virtual network** **unchecked** *(only needed in banks when reaching private self-hosted GitLab/Private Link endpoints)*.
   - Click **Apply**.
3. Run the bootstrap script:
   ```powershell
   git clone https://github.com/<your-github-username>/Databricks_CI_CD_enterprise.git
   cd Databricks_CI_CD_enterprise
   ./bootstrap/bootstrap.ps1 -GitHubOrg "<your-github-username>"
   ```

---

## 3. IDs & Variables to Configure After Bootstrap

> **No Client Secret is needed.** Federated credentials stay in Azure Entra ID as OIDC trust rules—only copy the IDs below.

### GitHub Repository Secrets (`Settings → Secrets and variables → Actions → Secrets`)
- `AZURE_CLIENT_ID` *(printed by `bootstrap.ps1`)*
- `AZURE_TENANT_ID` *(printed by `bootstrap.ps1`)*
- `AZURE_SUBSCRIPTION_ID` *(printed by `bootstrap.ps1`)*
- `DATABRICKS_ACCOUNT_ID` *(from `https://accounts.azuredatabricks.net` → top-right profile menu)*

### GitHub Repository Variables (`Settings → Secrets and variables → Actions → Variables`)
- `TFSTATE_RG` (`rg-dbx-platform-tfstate`)
- `TFSTATE_SA` (`stdbxplatstateXXXX`)
- `TFSTATE_CONTAINER` (`tfstate`)
- `METASTORE_ID` *(optional: your `eastus` Unity Catalog Metastore UUID, or `""` if not yet created)*

### One-Time Manual Portal Steps
1. **Databricks Account Console (`accounts.azuredatabricks.net`):**
   - Go to **User management → Service principals → Add service principal** → paste `AZURE_CLIENT_ID` (`sp-dbx-platform-terraform`) → enable **Account Admin**.
2. **GitHub Environments & Branch Protection:**
   - Create `dev` and `prod` environments (**Settings → Environments**); add **Required reviewers** (Managers) on `prod`.
   - Enable Branch Protection on `main` (require PR + `.github/CODEOWNERS` approval + `terraform-plan` check).
