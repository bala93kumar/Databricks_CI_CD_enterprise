"""
Parses platform_config/*.yaml and generates docs/PLATFORM_INVENTORY.md
with an up-to-date environment toggle table, RBAC matrix, project catalog
inventory, Service Principal list, and Mermaid architecture diagram.
"""

from pathlib import Path
import yaml


ROOT = Path(__file__).resolve().parent.parent
CONFIG_DIR = ROOT / "platform_config"
OUT_FILE = ROOT / "docs" / "PLATFORM_INVENTORY.md"


def load_yaml(filename: str) -> dict:
    with open(CONFIG_DIR / filename, "r", encoding="utf-8") as f:
        return yaml.safe_load(f) or {}


def main() -> None:
    envs = load_yaml("environments.yaml").get("environments", {})
    groups = load_yaml("groups.yaml").get("groups", {})
    users = load_yaml("users.yaml").get("users", [])
    projects = load_yaml("projects.yaml").get("projects", {})
    ml_apps = load_yaml("ml_apps.yaml")

    lines = [
        "# Platform Inventory (Auto-Generated)",
        "",
        "> Do not edit manually. Generated from `platform_config/*.yaml` by `scripts/generate_inventory.py`.",
        "",
        "## 1. Environments & FinOps / Enterprise Toggles",
        "",
        "| Environment | Workspace | SKU | `no_public_ip` | `enable_private_link` | `enable_ncc` | `enable_prometheus_grafana` | Budget (USD) |",
        "| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: |",
    ]

    for env_name, cfg in envs.items():
        lines.append(
            f"| `{env_name}` | `{cfg['workspace_name']}` | `{cfg['sku']}` | "
            f"`{cfg['no_public_ip']}` | `{cfg['enable_private_link']}` | "
            f"`{cfg.get('enable_ncc', False)}` | `{cfg['enable_prometheus_grafana']}` | "
            f"${cfg['monthly_budget_usd']} |"
        )

    lines.extend([
        "",
        "## 2. Domain Projects & Service Principals",
        "",
        "| Project | Catalog | Schemas | Owner Group | Reader Groups | Pipeline SP | Secret Scope |",
        "| :--- | :--- | :--- | :--- | :--- | :--- | :--- |",
    ])

    for proj_key, proj in projects.items():
        schemas = ", ".join(f"`{s}`" for s in proj.get("schemas", []))
        readers = ", ".join(f"`{g}`" for g in proj.get("reader_groups", []))
        lines.append(
            f"| `{proj_key}` | `{proj['catalog_name']}` | {schemas} | "
            f"`{proj['owner_group']}` | {readers} | `{proj['pipeline_sp_name']}` | "
            f"`{proj['secret_scope_name']}` |"
        )

    lines.extend([
        "",
        "## 3. RBAC Groups & Entitlements",
        "",
        "| Group | Description | Workspace Access | Allow Cluster Create | SQL Access |",
        "| :--- | :--- | :---: | :---: | :---: |",
    ])

    for g_name, g_cfg in groups.items():
        ent = g_cfg.get("entitlements", {})
        lines.append(
            f"| `{g_name}` | {g_cfg.get('description', '')} | "
            f"`{ent.get('workspace_access', True)}` | "
            f"`{ent.get('allow_cluster_create', False)}` | "
            f"`{ent.get('databricks_sql_access', True)}` |"
        )

    lines.extend([
        "",
        "## 4. Users",
        "",
        "| Display Name | Email | Groups |",
        "| :--- | :--- | :--- |",
    ])

    for u in users:
        u_groups = ", ".join(f"`{g}`" for g in u.get("groups", []))
        lines.append(f"| {u['display_name']} | `{u['email']}` | {u_groups} |")

    lines.extend([
        "",
        "## 5. ML Models & Databricks Apps",
        "",
        f"- **Registered Models:** {len(ml_apps.get('ml_models', []))}",
        f"- **Serving Endpoints (Scale-to-Zero):** {len(ml_apps.get('model_serving_endpoints', []))}",
        f"- **Databricks Apps:** {len(ml_apps.get('databricks_apps', []))}",
        "",
    ])

    OUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    OUT_FILE.write_text("\n".join(lines), encoding="utf-8")
    print(f"Generated {OUT_FILE}")


if __name__ == "__main__":
    main()
