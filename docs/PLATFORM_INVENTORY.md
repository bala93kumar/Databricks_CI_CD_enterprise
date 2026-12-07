# Platform Inventory (Auto-Generated)

> Do not edit manually. Generated from `platform_config/*.yaml` by `scripts/generate_inventory.py`.

## 1. Environments & FinOps / Enterprise Toggles

| Environment | Workspace | SKU | `no_public_ip` | `enable_private_link` | `enable_ncc` | `enable_prometheus_grafana` | Budget (USD) |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `dev` | `dbx-platform-dev` | `premium` | `True` | `False` | `False` | `False` | $25 |
| `prod` | `dbx-platform-prod` | `premium` | `True` | `False` | `False` | `False` | $50 |

## 2. Domain Projects & Service Principals

| Project | Catalog | Schemas | Owner Group | Reader Groups | Pipeline SP | Secret Scope |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `retail` | `retail` | `bronze`, `silver`, `gold` | `data_engineers` | `app_viewers`, `ml_engineers` | `sp-retail-pipeline` | `retail-kv-scope` |
| `finance` | `finance` | `bronze`, `silver`, `gold` | `data_engineers` | `app_viewers` | `sp-finance-pipeline` | `finance-kv-scope` |

## 3. RBAC Groups & Entitlements

| Group | Description | Workspace Access | Allow Cluster Create | SQL Access |
| :--- | :--- | :---: | :---: | :---: |
| `platform_admins` | Platform engineering & infrastructure administrators | `True` | `True` | `True` |
| `data_engineers` | Data product engineers developing medallion pipelines | `True` | `False` | `True` |
| `ml_engineers` | ML engineers managing UC Registered Models & Serving endpoints | `True` | `False` | `True` |
| `app_viewers` | Business consumers with read-only access to Gold & Databricks Apps | `True` | `False` | `True` |

## 4. Users

| Display Name | Email | Groups |
| :--- | :--- | :--- |
| Balakumar Seetharaman | `balakumar.seetharaman@outlook.com` | `platform_admins`, `data_engineers` |
| dbx_admin | `dbxadmin@balakumarseetharamanoutlook.onmicrosoft.com` | `platform_admins`, `data_engineers` |
| Platform Admin | `admin.platform@example.com` | `platform_admins` |
| Retail Data Engineer | `engineer.retail@example.com` | `data_engineers` |
| ML Lead | `ml.lead@example.com` | `ml_engineers` |
| Business Analyst | `analyst.viewer@example.com` | `app_viewers` |

## 5. ML Models & Databricks Apps

- **Registered Models:** 1
- **Serving Endpoints (Scale-to-Zero):** 1
- **Databricks Apps:** 1
