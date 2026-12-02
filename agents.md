# Handoff Prompt: Enterprise Azure Databricks Platform-as-a-Product (v2)

## Context & Lessons Learned from v1
We previously built and verified an Azure Databricks Two-Repo CI/CD PoC (`Databricks_CI_CD_apps` + `pyspark-pipeline`) and cleanly destroyed all v1 Azure resources (`dbx-demo-cicd-rg`, DEV/PROD workspaces, old SPs).

In **v2 (this new repository + separate Developer Golden Template Repo)**, we are building a production-grade, YAML-driven **Enterprise Two-Repo Lakehouse Platform** that fixes v1's architectural gaps from Day 1:
1. **Separate Bootstrap State Storage:** `tfstate` lives in its own dedicated management Resource Group/Storage Account (never inside DEV workload storage) with **separate state files for `dev` and `prod`** (eliminating `-target=` hacks in CI/CD).
2. **Modular YAML-Driven Control Plane:** `platform_config/*.yaml` files parsed via Terraform `yamldecode()`, feeding reusable `terraform/modules/` (`networking`, `security`, `governance`, `ml_apps`, `observability`).
3. **Zero-CLI Project Initiation:** Developers do NOT need `databricks bundle init` or local Databricks CLI; new projects use a separate **Golden Template Developer Repo** / automated onboarding pipeline, and only CI/CD runners deploy via Service Principals.
4. **FinOps Guardrails (₹0 Standby Cost):** Custom VNet Injection without NAT Gateway (for lab/demo), `Standard_D4ds_v4` (East US Pay-As-You-Go quota = 10 cores; v5 = 0 cores), `allow_cluster_create = false`, 10-min auto-termination, `scale_to_zero_enabled = true` on Model Serving, and Serverless/Spot for jobs.

---

## Core Platform Requirements to Architect & Implement

### A. Self-Service Governance, Identity & Catalogs (Repo 1: Platform Admin)
1. **Easier Catalog Management (`platform_config/projects.yaml`):**
   - Domain-oriented medallion catalogs/schemas (`<domain>.bronze/silver/gold`) with workspace binding (no `_dev`/`_prod` table name prefixes so SQL/PySpark is 100% portable).
2. **Easier User Onboarding (`platform_config/users.yaml` + IssueOps):**
   - Declarative YAML user list + optional GitHub IssueOps form that auto-opens a PR, plus Entra ID SCIM 2.0 sync readiness.
3. **Groups & Group-Based RBAC (`platform_config/groups.yaml`):**
   - Provision `databricks_group` & `databricks_group_member` (`platform_admins`, `data_engineers`, `ml_engineers`, `app_viewers`). Bind all `databricks_grant` rules to **groups**, never individual users.
4. **Automated Documentation (`docs/PLATFORM_INVENTORY.md`):**
   - GitHub Actions workflow + Python script that parses `platform_config/*.yaml` on every PR/merge and auto-generates an up-to-date RBAC matrix, project catalog inventory, SP list, and Mermaid architecture diagrams.
5. **New Project Onboarding ("Project-in-a-Box"):**
   - Adding 1 project entry in `projects.yaml` provisions: schemas/catalog, team group, `<project>-pipeline-sp`, Key Vault secret scope, UC grants, and scaffolds a starter Developer Repo from the Golden Template without `databricks bundle init`.

### B. Security, ML Governance & Databricks Apps (Repo 1: Platform Admin)
6. **Secrets via Azure Key Vault (`security.tf`):**
   - `azurerm_key_vault` as Single Source of Truth + Key Vault-backed `databricks_secret_scope` + `databricks_secret_acl` scoped to project groups/SPs.
7. **ML Model Governance & Serving (`ml_apps.tf`):**
   - Unity Catalog Registered Models (`CREATE_MODEL`, `EXECUTE` grants) + `databricks_model_serving` with `scale_to_zero_enabled = true` + MLflow experiment permissions.
8. **Databricks Apps Management (`ml_apps.tf`):**
   - Declarative `databricks_app` + `databricks_permissions` (e.g., `app_viewers` group access in PROD).

### C. Observability, FinOps & ServiceNow (Repo 1: Platform Admin)
9. **Observability (Prometheus / Grafana / Dynatrace):**
   - Spark native `PrometheusServlet` (`spark.ui.prometheus.enabled = true`) + init script (`node_exporter` on `:9100` / Dynatrace OneAgent option) via `databricks_workspace_file` + Azure Monitor diagnostics (`azurerm_monitor_diagnostic_setting`) + optional on-demand Azure Container Group (Prometheus + Grafana).
10. **Cost Monitoring (FinOps):**
    - `azurerm_consumption_budget_resource_group` + Databricks System Tables (`system.billing.usage`, `system.compute.clusters`) SQL queries & `databricks_alert`.
11. **ServiceNow Ticketing Integration:**
    - `databricks_notification_destination` webhook to ServiceNow Table API (`/api/now/table/incident`).

---

## D. Autonomous Self-Healing & Triage Agents (AIOps)

### Agent 1: CI/CD Self-Healing Agent (GitHub Actions — No MCP Needed)
- **Trigger:** Runs on `if: failure()` in Terraform (Repo 1) and DABs/pytest (Repo 2) GitHub Actions workflows.
- **Behavior:** Captures failed step logs + relevant `.tf`/`.yml`/`.py` files, calls an LLM API (e.g., Gemini Flash / Claude), diagnoses root cause, and **posts a concrete fix diff on the PR or opens an auto-fix PR/branch**.

### Agent 2: Databricks Runtime L1/L2 Troubleshooting & Escalation Agent (FastMCP Architecture)
- **Architecture:** Built with **FastMCP** (`mcp` Python SDK) so the exact same tool servers run **ephemerally over `stdio`** (in GitHub Actions / Azure Function Consumption Plan for **₹0 standby cost** in PoC) and over **HTTP/SSE** (in AKS/Container Apps for Enterprise Production, shared with human L3 engineers in IDEs).
- **MCP Servers to Build (`agents/mcp_servers/`):**
  - `databricks_mcp`: Pulls job run output, Spark driver/executor stderr logs, cluster events, and UC permissions.
  - `observability_mcp`: Queries Prometheus/Grafana/Dynatrace metrics (OOM `ExitCode 137`, GC pauses, disk spill, task skew) around the failure window.
  - `github_mcp`: Checks recent commits/PRs touching the failing pipeline in Repo 2.
  - `knowledge_mcp`: Searches `agents/knowledge_base/*.md` runbooks AND closed ServiceNow/GitHub Issues (`search_resolved_incidents`) so the agent learns from every past failure without retraining the LLM.
  - `servicenow_mcp`: Checks for duplicate open tickets and creates/updates ServiceNow Incidents (`/api/now/table/incident`).
- **Behavior:**
  1. Triggered by Databricks Job failure webhook / SQL alert / SLA breach.
  2. Queries `knowledge_mcp` + `databricks_mcp` + `observability_mcp` + `github_mcp`.
  3. Performs initial L1/L2 troubleshooting (classifies transient vs. code/infra failure; attempts safe bounded retry for transient spot/cloud errors).
  4. **Escalates when unresolved:** Automatically creates a detailed ServiceNow Incident ticket (root cause, run URL, stderr summary, suggested fix) and alerts the owning team/users (Slack/Teams/Email).
  5. **Closed-Loop Learning:** Post-resolution workflow summarizes closed ServiceNow/GitHub incidents into new `agents/knowledge_base/*.md` runbooks via PR.

---

## E. Separate Developer Pipeline Repo (Repo 2 / Golden Template: e.g. `databricks-pipeline-template`)
- **Strict Two-Repo Separation:** Zero Azure infra or Terraform code in Repo 2; data product teams work only within the governance boundaries created by Repo 1.
- **Authentication:** Uses ONLY the project's least-privilege Service Principal (`<project>-pipeline-sp` via `ARM_CLIENT_ID`, `ARM_CLIENT_SECRET`, `ARM_TENANT_ID` in Repo 2 GitHub Secrets — zero `terraform-sp` access, zero PATs).
- **Zero-CLI Onboarding:** Structured as a GitHub Template Repo (`databricks.yml`, `src/`, `tests/`, `requirements.txt`, `.github/workflows/deploy.yml`). Developers never run `databricks bundle init`; only CI/CD runners run `databricks bundle validate` and `databricks bundle deploy -t dev|prod`.
- **Shift-Left Quality & Data Quality Gate:**
  - `pytest` + `chispa` unit tests using local SparkSession on free GitHub Ubuntu runners before deploy.
  - Platform Data Quality gate (Great Expectations / expectations-as-code) validating Bronze -> Silver promotion and routing bad records to quarantine.
- **FinOps & Alerting:** Jobs in `databricks.yml` default to **Serverless compute** (or `SPOT_WITH_FALLBACK_AZURE` with `first_on_demand = 1` for multi-node) and wire `notifications.on_failure` to **Agent 2 / ServiceNow webhook** created by Repo 1.

---

## Immediate First Task
1. Help me design the folder structure for **Repo 1 (Platform Control Plane)** (`bootstrap/`, `platform_config/`, `terraform/modules/`, `scripts/`, `agents/`, and `.github/workflows/`) and **Repo 2 (Golden Template Developer Repo)**.
2. Remind me of the exact one-time Azure bootstrap commands (creating the isolated `tfstate` storage account + OIDC/Service Principal) before we write and validate Phase 1.
3. Do not run destructive or cloud commands automatically — give me the exact commands when Azure actions are needed.
