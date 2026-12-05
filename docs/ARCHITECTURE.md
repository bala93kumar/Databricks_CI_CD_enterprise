# Enterprise Platform Architecture & Operations Guide

This document explains how the platform works in plain terms: how the **PR & Manager Approval flow** works, how the **₹0 vs. Enterprise Network Toggles** behave, and how **Repo 1 (Platform)** separates from **Repo 2 (Developer Pipelines)**.

---

## 1. Admin PR → Manager Approval → Deployment Flow

```mermaid
flowchart LR
    ADMIN["Platform Admin / Bot\n(GitHub App Token)"] -->|"1. Edits platform_config/*.yaml\n& Opens PR"| PR["Pull Request"]
    PR -->|"2. Auto-Runs"| CI_PLAN["GitHub Actions\nterraform plan (dev + prod)\n(Azure OIDC)"]
    CI_PLAN -->|"3. Review & Approve"| MGR["Managers\n(.github/CODEOWNERS)"]
    MGR -->|"4. Merge to main"| DEV["Apply: dev\n(dev.terraform.tfstate)"]
    DEV -->|"5. Environment Gate\n(Manager Approval)"| PROD["Apply: prod\n(prod.terraform.tfstate)"]
```

* **Zero Long-Lived Secrets:** GitHub Actions authenticates to Azure via **OIDC Federated Credentials**.
* **Isolated State:** `dev.terraform.tfstate` and `prod.terraform.tfstate` are stored in a dedicated management storage account (`rg-dbx-platform-tfstate`), never inside workload storage.

---

## 2. Network Modes: ₹0 Lab Default vs. Enterprise Toggle

Controlled in `platform_config/environments.yaml` per environment:

| Setting | Lab / PoC (`false`) | Enterprise / Bank (`true`) |
| :--- | :--- | :--- |
| `no_public_ip` | Cluster VMs get ephemeral public IPs (`pip install` works without NAT) | **SCC Enabled:** Cluster VMs have **private IPs only** |
| `enable_nat_gateway` | No NAT Gateway (**₹0 standby**) | Provisions **Azure NAT Gateway** (~$36.50/mo) for 1 static egress IP |
| `enable_private_link` | Workspace, ADLS & Key Vault use public endpoints (protected by Entra ID + RBAC) | **Private Endpoints + Private DNS** (`public_network_access_enabled = false`) |
| `enable_prometheus_grafana` | Disabled (**₹0 standby**) | Spins up on-demand **Azure Container Group** (Prometheus + Grafana) |

---

## 3. Two-Repo Separation (Platform vs. Data Teams)

* **Repo 1 (`Databricks_CI_CD_enterprise` — This Repo):** Owned by Platform Admins & Managers. Provisions VNets, Workspaces, Key Vault, Unity Catalogs/Schemas, RBAC Groups, and `<project>-pipeline-sp` Service Principals.
* **Repo 2 (`databricks-pipeline-template` — Developer Repo):** Owned by Data Engineers. Contains **zero Terraform/Azure infra**. Deploys Databricks Asset Bundles (`databricks.yml`) using only `<project>-pipeline-sp`.
