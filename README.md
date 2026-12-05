# Enterprise Azure Databricks Platform-as-a-Product (v2)

A modular, YAML-driven **Platform Control Plane (Repo 1)** for Azure Databricks, designed with strict **Two-Repo CI/CD separation**, **₹0 standby FinOps defaults**, and **one-flag Enterprise/Bank network isolation toggles**.

---

## Folder Structure (At a Glance)

```text
├── bootstrap/                  # One-time Azure setup (isolated tfstate + OIDC SP)
├── platform_config/            # Edit ONLY these YAML files to manage the platform
│   ├── environments.yaml       # dev/prod settings & enterprise network toggles
│   ├── projects.yaml           # Domain catalogs (bronze/silver/gold) + Pipeline SPs
│   ├── groups.yaml             # Group-based RBAC & entitlements
│   ├── users.yaml              # Declarative user onboarding
│   └── ml_apps.yaml            # UC Models, scale-to-zero Serving, Databricks Apps
├── terraform/                  # Modular IaC reading platform_config/*.yaml
│   ├── main.tf / backend.tf    # Separate dev.terraform.tfstate & prod.terraform.tfstate
│   └── modules/
│       ├── networking/         # VNet Injection, NAT Gateway toggle, Private Link toggle
│       ├── security/           # Key Vault, Secret Scopes, Project Pipeline SPs
│       ├── governance/         # Groups, Users, UC Catalogs/Schemas, Group Grants
│       ├── ml_apps/            # UC Registered Models & Databricks Apps
│       └── observability/      # Prometheus/Dynatrace init script, Azure Monitor, Budgets, ServiceNow
├── scripts/
│   └── generate_inventory.py   # Auto-generates docs/PLATFORM_INVENTORY.md
├── docs/
│   ├── ARCHITECTURE.md         # Visual guide: toggles, governance, PR approval flow
│   └── PLATFORM_INVENTORY.md   # Auto-generated live inventory
└── .github/
    ├── CODEOWNERS              # Requires Manager approval on all PRs
    ├── ISSUE_TEMPLATE/         # Self-service user & project onboarding forms
    └── workflows/              # terraform-ci.yml (OIDC plan/apply) & docs-inventory.yml
```

---

## Quick Start

1. **One-Time Azure Bootstrap:** Follow [bootstrap/README.md](bootstrap/README.md) and run `bootstrap/bootstrap.ps1`.
2. **Configure GitHub Secrets & Environments:** Add OIDC secrets + `dev` / `prod` environment reviewers (Managers).
3. **Make Changes via PR:**
   - Admin (or Admin Bot/GitHub App) edits `platform_config/*.yaml` and raises a PR.
   - GitHub Actions runs `terraform plan` for `dev` and `prod` + updates inventory docs.
   - Managers review & approve the PR (`.github/CODEOWNERS`), then approve `prod` deployment in GitHub Environments.

## Cost Mode Toggle (`platform_config/environments.yaml`)

* **Default (`false` in both `dev` and `prod`):** **~₹0 / month standby** (`no_public_ip: false`, `enable_nat_gateway: false`, `enable_private_link: false`, `enable_prometheus_grafana: false`).
* **Enterprise / Bank Demo (`true` in `prod`):** Flip `no_public_ip: true`, `enable_nat_gateway: true`, `enable_private_link: true` in `environments.yaml` → raise PR → Manager approves → Private Link + SCC + Static Egress enabled on demand.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for full diagrams and design details.
