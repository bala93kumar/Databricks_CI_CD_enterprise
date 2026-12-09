# ADIA Interview Hands-On Lab Playbook

Use this checklist to practice **NPIP (No Public IP), VNet Injection, Subnet IP Math, NAT Gateway, and Private Link DNS** in `dev`, and then return the environment to **~₹0/month standby**.

---

## Step 1: Enable Enterprise Network Toggles (`dev`)

In `platform_config/environments.yaml` under `environments.dev`, set:

```yaml
no_public_ip: true
enable_nat_gateway: true
enable_private_link: true
```

Raise a PR → merge to `main` → `apply_dev` will provision:
- `nat-dbx-dev` + `pip-dbx-nat-dev` (static egress IP)
- `pe-dbx-ui-dev` in `snet-private-endpoints-dev` (`10.10.3.0/24`)
- `privatelink.azuredatabricks.net` Private DNS Zone linked to `vnet-dbx-dev`
- `public_network_access_enabled = false` on the workspace & Key Vault

> **Note:** Because `public_network_access_enabled` becomes `false`, you will access the workspace UI from a VM/Bastion/VPN inside `vnet-dbx-dev` (or temporarily keep `enable_private_link: false` while testing NPIP + NAT from your laptop browser, then enable `enable_private_link: true` to verify Private DNS).

---

## Step 2: Verify Key Interview Concepts Live

1. **2-IP Rule & NPIP (`no_public_ip = true`):**
   - Start a 1-node `Standard_D4ds_v4` cluster.
   - In Azure Portal, open `rg-dbx-platform-dev-managed` → **Network interfaces** and verify the VM has **no Public IP** and consumes private IPs from `snet-dbx-public-dev` (`10.10.1.0/24`) and `snet-dbx-private-dev` (`10.10.2.0/24`).
   - Open `vnet-dbx-dev` → **Subnets** to inspect available IP count.
2. **Private Link DNS (`enable_private_link = true`):**
   - From a notebook or VM inside `vnet-dbx-dev`, run:
     ```bash
     nslookup adb-<workspace-id>.<num>.azuredatabricks.net
     nslookup tunnel.eastus.azuredatabricks.net
     ```
   - Confirm both resolve to `10.10.3.x` instead of a public IP.
3. **Static Egress (`enable_nat_gateway = true`):**
   - Run `%pip install duckdb` in a notebook to verify outbound PyPI traffic routes through `nat_gateway_public_ip`.

---

## Step 3: Return to Idle (~₹0/month Standby)

After your lab session, set the 3 toggles back to `false` in `platform_config/environments.yaml`:

```yaml
no_public_ip: false
enable_nat_gateway: false
enable_private_link: false
```

Merge the PR → Terraform destroys the NAT Gateway, Public IP, Private Endpoint, and Private DNS Zone, returning `dev` to **~₹0/month standby**.
