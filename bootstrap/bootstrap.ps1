<#
.SYNOPSIS
    One-time Azure Bootstrap for Enterprise Databricks Platform (v2).
.DESCRIPTION
    Creates:
      1. Isolated management Resource Group & Storage Account for Terraform state (separate dev/prod state keys).
      2. Platform Terraform Admin Service Principal (sp-dbx-platform-terraform) with Subscription Contributor + UAA + Blob Data Contributor.
      3. GitHub Actions OIDC Federated Credentials (pull_request, environment:dev, environment:prod, main).
    Never run automatically by CI/CD; execute manually once by an Azure Subscription Owner.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$GitHubOrg,

    [string]$GitHubRepo = "Databricks_CI_CD_enterprise",
    [string]$Location = "eastus",
    [string]$ManagementRg = "rg-dbx-platform-tfstate",
    [string]$StorageContainer = "tfstate",
    [string]$SpName = "sp-dbx-platform-terraform"
)

$ErrorActionPreference = "Stop"

Write-Host "=== 1. Verifying Azure CLI Login ===" -ForegroundColor Cyan
$account = az account show | ConvertFrom-Json
$SubscriptionId = $account.id
$TenantId = $account.tenantId
Write-Host "Using Subscription: $($account.name) ($SubscriptionId)" -ForegroundColor Green

$Suffix = Get-Random -Minimum 1000 -Maximum 9999
$StorageAccount = "stdbxplatstate$Suffix"

Write-Host "`n=== 2. Creating Isolated tfstate Resource Group & Storage Account ===" -ForegroundColor Cyan
az group create --name $ManagementRg --location $Location | Out-Null

az storage account create `
    --name $StorageAccount `
    --resource-group $ManagementRg `
    --location $Location `
    --sku Standard_LRS `
    --kind StorageV2 `
    --min-tls-version TLS1_2 `
    --allow-blob-public-access false | Out-Null

az storage account blob-service-properties update `
    --account-name $StorageAccount `
    --resource-group $ManagementRg `
    --enable-versioning true | Out-Null

az storage container create `
    --name $StorageContainer `
    --account-name $StorageAccount `
    --auth-mode login | Out-Null

Write-Host "Created Storage Account: $StorageAccount/$StorageContainer" -ForegroundColor Green

Write-Host "`n=== 3. Creating Platform Terraform Admin Service Principal ===" -ForegroundColor Cyan
$AppId = az ad app create --display-name $SpName --query appId -o tsv
$SpObjectId = az ad sp create --id $AppId --query id -o tsv

az role assignment create `
    --assignee-object-id $SpObjectId `
    --assignee-principal-type ServicePrincipal `
    --role "Contributor" `
    --scope "/subscriptions/$SubscriptionId" | Out-Null

az role assignment create `
    --assignee-object-id $SpObjectId `
    --assignee-principal-type ServicePrincipal `
    --role "User Access Administrator" `
    --scope "/subscriptions/$SubscriptionId" | Out-Null

$SaId = az storage account show --name $StorageAccount --resource-group $ManagementRg --query id -o tsv
az role assignment create `
    --assignee-object-id $SpObjectId `
    --assignee-principal-type ServicePrincipal `
    --role "Storage Blob Data Contributor" `
    --scope $SaId | Out-Null

Write-Host "`n=== 4. Configuring GitHub Actions OIDC Federated Credentials ===" -ForegroundColor Cyan
$Subjects = @(
    @{ Name = "github-pr";       Subject = "repo:${GitHubOrg}/${GitHubRepo}:pull_request" },
    @{ Name = "github-main";     Subject = "repo:${GitHubOrg}/${GitHubRepo}:ref:refs/heads/main" },
    @{ Name = "github-env-dev";  Subject = "repo:${GitHubOrg}/${GitHubRepo}:environment:dev" },
    @{ Name = "github-env-prod"; Subject = "repo:${GitHubOrg}/${GitHubRepo}:environment:prod" }
)

foreach ($item in $Subjects) {
    $params = @{
        name        = $item.Name
        issuer      = "https://token.actions.githubusercontent.com"
        subject     = $item.Subject
        description = "GitHub Actions OIDC for $($item.Name)"
        audiences   = @("api://AzureADTokenExchange")
    } | ConvertTo-Json -Compress

    az ad app federated-credential create --id $AppId --parameters $params | Out-Null
    Write-Host "  Added federated credential: $($item.Name)" -ForegroundColor Gray
}

Write-Host "`n=== BOOTSTRAP COMPLETE ===" -ForegroundColor Green
Write-Host "Add these values to GitHub Repository Secrets / Variables:" -ForegroundColor Yellow
Write-Host "  AZURE_CLIENT_ID       = $AppId"
Write-Host "  AZURE_TENANT_ID       = $TenantId"
Write-Host "  AZURE_SUBSCRIPTION_ID = $SubscriptionId"
Write-Host "  TFSTATE_RG            = $ManagementRg"
Write-Host "  TFSTATE_SA            = $StorageAccount"
Write-Host "  TFSTATE_CONTAINER     = $StorageContainer"
Write-Host "`nIMPORTANT MANUAL STEP:" -ForegroundColor Magenta
Write-Host "  Add '$SpName' ($AppId) as an Account Admin in Azure Databricks Account Console (accounts.azuredatabricks.net)."
