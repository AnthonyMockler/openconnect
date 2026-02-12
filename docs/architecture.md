# OpenConnect Architecture

Last updated: February 12, 2026

## Overview
OpenConnect is a simple Streamlit application packaged as a single Docker container.
The deployed container runs two processes:

- Nginx reverse proxy on port `8501` (public ingress, HTTP Basic Auth gate).
- Streamlit app on `127.0.0.1:8502` (internal upstream).

Local parquet files (`ookla.parquet`, `combined.parquet`) are shipped in the image and loaded at runtime.
No external blob storage is used for these datasets.

## Runtime Request Flow
1. Client calls App Service endpoint (`https://openconnect-sitrep.azurewebsites.net`).
2. Azure App Service forwards traffic to container port `8501` (`WEBSITES_PORT=8501`).
3. Nginx handles routing:
   - `GET /healthz` returns `200` without auth.
   - All other routes require HTTP Basic Auth.
4. Authenticated requests are proxied to Streamlit (`127.0.0.1:8502`).
5. Streamlit renders UI, loads/joins parquet data, queries OSM endpoints, and returns interactive views.

## Process Model
Container startup is managed by `docker/entrypoint.sh`:

1. Validate auth env vars (`BASIC_AUTH_USERNAME`, `BASIC_AUTH_PASSWORD`).
2. Render Nginx config with runtime realm (`BASIC_AUTH_REALM`, default `OpenConnect`).
3. Generate `/etc/nginx/.htpasswd` from env credentials.
4. Start Streamlit in background on `127.0.0.1:8502`.
5. Start Nginx in foreground.
6. Monitor both PIDs; exit non-zero if either process dies.

## Data and External Dependencies

In-image datasets:
- `ookla.parquet`
- `combined.parquet`

Remote dependencies at runtime:
- OpenStreetMap Nominatim API (geocoding and area lookup).
- OpenStreetMap Overpass API (facility extraction).
- Mapbox tile/style endpoints used by map visualizations.

## Repository Components
- `/Users/anthonymockler/Documents/unicef/openconnect/interactive.py`: Main Streamlit app logic.
- `/Users/anthonymockler/Documents/unicef/openconnect/Dockerfile`: Container build and runtime dependencies.
- `/Users/anthonymockler/Documents/unicef/openconnect/docker/nginx.conf`: Auth gateway and proxy config.
- `/Users/anthonymockler/Documents/unicef/openconnect/docker/entrypoint.sh`: Multi-process bootstrap/health monitoring.
- `/Users/anthonymockler/Documents/unicef/openconnect/docs/azure-deployment-plan.md`: Azure deployment runbook.

## Configuration Surface

Application auth env vars:
- `BASIC_AUTH_USERNAME` (required)
- `BASIC_AUTH_PASSWORD` (required)
- `BASIC_AUTH_REALM` (optional; default `OpenConnect`)

Azure App Service settings:
- `WEBSITES_PORT=8501`
- `STREAMLIT_SERVER_HEADLESS=true`

## Operational Characteristics
- Stateless runtime (no server-side persistent state).
- Scale behavior tied to App Service plan (`webplan`).
- Startup latency depends on container cold start and Streamlit/parquet initialization.
- First request after restart can briefly return `502` during warm-up; retry usually succeeds.

## Known Constraints
- Depends on external OSM services for facility lookups.
- Basic Auth is single shared credential pair for now (no SSO, no per-user roles).
- Secrets are currently managed via App Service settings (Key Vault integration not yet implemented).
