# Azure Deployment Runbook (App Service Custom Container)

Last updated: February 12, 2026

## Environment Baseline
Use these shared defaults unless told otherwise:

- Subscription/workspace: `test_infra`
- Resource group: `sitrep_registry`
- Container registry: `sitrepregistry`
- App Service plan: `webplan` (Linux)
- Current app name: `openconnect-sitrep`
- Live URL: `https://openconnect-sitrep.azurewebsites.net/`

## What This Deploys
- Docker image built in ACR (`sitrepregistry.azurecr.io`).
- Linux Web App container on existing `webplan`.
- Nginx + Streamlit runtime with Basic Auth enabled.
- Parquet files bundled into the image (no external blob dependency).

## 1. Preflight Checks

```bash
WORKSPACE="test_infra"
RG="sitrep_registry"
ACR="sitrepregistry"
PLAN="webplan"
APP="openconnect-sitrep"
IMAGE="openconnect:<new-tag>"

az login
az account set --subscription "$WORKSPACE"
az account show --query '{name:name,id:id}' -o table
az group show --name "$RG" -o table
az acr show --name "$ACR" --resource-group "$RG" -o table
az appservice plan show --name "$PLAN" --resource-group "$RG" --query '{name:name,isLinux:reserved,sku:sku.name}' -o table
az webapp show --resource-group "$RG" --name "$APP" --query '{name:name,state:state,defaultHostName:defaultHostName}' -o table
```

If the app does not exist, create it in Step 4.

## 2. Build and Push Image to ACR

```bash
az acr build \
  --registry "$ACR" \
  --image "$IMAGE" \
  /Users/anthonymockler/Documents/unicef/openconnect
```

## 3. Resolve Registry Credentials (Fast Path)

```bash
ACR_SERVER="$(az acr show --name "$ACR" --resource-group "$RG" --query loginServer -o tsv)"
az acr update --name "$ACR" --admin-enabled true
ACR_USER="$(az acr credential show --name "$ACR" --query username -o tsv)"
ACR_PASS="$(az acr credential show --name "$ACR" --query 'passwords[0].value' -o tsv)"
```

Note for `zsh`: keep `'passwords[0].value'` quoted to avoid glob expansion errors.

## 4. Create or Update the Web App

Create if missing:

```bash
az webapp create \
  --resource-group "$RG" \
  --plan "$PLAN" \
  --name "$APP" \
  --container-image-name "$ACR_SERVER/$IMAGE"
```

Configure container image for both create and update paths:

```bash
az webapp config container set \
  --resource-group "$RG" \
  --name "$APP" \
  --container-image-name "$ACR_SERVER/$IMAGE" \
  --container-registry-url "https://$ACR_SERVER" \
  --container-registry-user "$ACR_USER" \
  --container-registry-password "$ACR_PASS"
```

## 5. Set Runtime Environment Variables

Set required app settings:

```bash
az webapp config appsettings set \
  --resource-group "$RG" \
  --name "$APP" \
  --settings \
    WEBSITES_PORT=8501 \
    STREAMLIT_SERVER_HEADLESS=true \
    BASIC_AUTH_USERNAME="<username>" \
    BASIC_AUTH_PASSWORD="<password>" \
    BASIC_AUTH_REALM="OpenConnect"
```

Restart:

```bash
az webapp restart --resource-group "$RG" --name "$APP"
```

## 6. Smoke Tests

```bash
APP_URL="https://$(az webapp show --resource-group "$RG" --name "$APP" --query defaultHostName -o tsv)"

curl -I "$APP_URL/"                                    # expected 401 (no auth)
curl -u "$BASIC_AUTH_USERNAME:$BASIC_AUTH_PASSWORD" -I "$APP_URL/"  # expected 200
curl -I "$APP_URL/healthz"                             # expected 200 (no auth)
```

Enable logs if behavior does not match expectations:

```bash
az webapp log config --name "$APP" --resource-group "$RG" --docker-container-logging filesystem
az webapp log tail --name "$APP" --resource-group "$RG"
```

## 7. Troubleshooting Notes (From This Deployment)
- App Service names are globally unique (`openconnect` was unavailable; `openconnect-sitrep` was used).
- Prefer `--container-*` flags; older `--docker-*` flags are deprecated.
- First authenticated request can return `502` right after restart; retry after warm-up.
- If auth requests return `500`, check htpasswd file permissions in container startup logic.

## 8. Rollback
Rollback by switching to a previous image tag and restarting:

```bash
PREV_IMAGE="openconnect:<previous-tag>"
az webapp config container set \
  --resource-group "$RG" \
  --name "$APP" \
  --container-image-name "$ACR_SERVER/$PREV_IMAGE" \
  --container-registry-url "https://$ACR_SERVER" \
  --container-registry-user "$ACR_USER" \
  --container-registry-password "$ACR_PASS"

az webapp restart --resource-group "$RG" --name "$APP"
```

## 9. Optional Hardening (Recommended)
Move from ACR admin credentials to managed identity + `AcrPull`:

```bash
PRINCIPAL_ID="$(az webapp identity assign --resource-group "$RG" --name "$APP" --query principalId -o tsv)"
REGISTRY_ID="$(az acr show --resource-group "$RG" --name "$ACR" --query id -o tsv)"
az role assignment create --assignee "$PRINCIPAL_ID" --scope "$REGISTRY_ID" --role AcrPull
APP_CONFIG_ID="$(az webapp config show --resource-group "$RG" --name "$APP" --query id -o tsv)"
az resource update --ids "$APP_CONFIG_ID" --set properties.acrUseManagedIdentityCreds=True
```
