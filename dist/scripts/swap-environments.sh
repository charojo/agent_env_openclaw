#!/bin/bash
set -e

# Swap Environments Script (Optimized Blue/Green Deployment)
# Implements "Drain & Swap" sequence with container restarts and health checks.

FORCE=false
KEEP_LATEST=false

for arg in "$@"; do
  case $arg in
    --force) FORCE=true ;;
    --keep-latest) KEEP_LATEST=true ;;
  esac
done

echo "🔄 Initiating Optimized Blue/Green Environment Swap..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

HOSTING_DIR="upstream/openclaw_data/workspace-main/wave-incubator/hosting"
NGINX_CONF="$HOSTING_DIR/nginx/conf.d/default.conf"
ENV_DIR="$HOSTING_DIR/nginx/env"
STATE_FILE="upstream/openclaw_data/workspace-main/active_staging.md"

if [ ! -f "$NGINX_CONF" ]; then
    echo "❌ Error: Nginx configuration not found at $NGINX_CONF"
    exit 1
fi

# -------------------------------------------------------------------------
# STEP 0: Identify Current Roles
# -------------------------------------------------------------------------
LIVE_CONTAINER=$(grep -A 2 "upstream live_backend" "$NGINX_CONF" | grep "server" | sed -E 's/.*server ([^:]+):3000;.*/\1/')
STAGING_CONTAINER=$(grep -A 2 "upstream staging_backend" "$NGINX_CONF" | grep "server" | sed -E 's/.*server ([^:]+):3000;.*/\1/')

if [ "$LIVE_CONTAINER" == "website-green-app" ]; then
    LIVE_SERVICE="website-green"
    STAGING_SERVICE="website-blue"
    LIVE_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_green"
    STAGING_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_blue"
    LIVE_ENV="$ENV_DIR/green.env"
    STAGING_ENV="$ENV_DIR/blue.env"
else
    LIVE_SERVICE="website-blue"
    STAGING_SERVICE="website-green"
    LIVE_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_blue"
    STAGING_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_green"
    LIVE_ENV="$ENV_DIR/blue.env"
    STAGING_ENV="$ENV_DIR/green.env"
fi

echo "📊 Current state: LIVE is [$LIVE_CONTAINER], STAGING is [$STAGING_CONTAINER]"

# -------------------------------------------------------------------------
# STEP 1: Sync Code to Staging & Update Staging Env for Prod
# -------------------------------------------------------------------------
echo "🔄 Updating Staging Base ($STAGING_DIR) with target code..."
# In a real scenario, this is where you'd pull fresh code or build.
# For this lab, we assume Staging is already updated by the user/agent.

echo "📝 Preparing Staging ($STAGING_CONTAINER) to become Production..."
sed -i 's/ENV_NAME=staging/ENV_NAME=prod/' "$STAGING_ENV"
sed -i 's/DATABASE_URL=.*myheadwave_staging/DATABASE_URL=postgresql:\/\/myheadwave:WespSW25xl9ESnNgRD3A@db:5432\/myheadwave/' "$STAGING_ENV"

echo "♻️ Recreating $STAGING_SERVICE to pick up production config..."
docker compose -f "$HOSTING_DIR/docker-compose.yml" up -d "$STAGING_SERVICE"

echo "♻️ Reloading Nginx to refresh container IPs..."
docker exec myheadwave-router nginx -s reload

# -------------------------------------------------------------------------
# STEP 2: Health Check on Staging
# -------------------------------------------------------------------------
echo "🔍 Running Health Check on $STAGING_CONTAINER (via port 8080)..."
HEALTH_STATUS=""
for i in {1..10}; do
    HEALTH_STATUS=$(curl -s http://localhost:8080/api/health | jq -r '.status' 2>/dev/null || echo "offline")
    if [ "$HEALTH_STATUS" == "ok" ]; then
        echo "✅ Health Check Passed!"
        break
    fi
    echo "  ...waiting for container to stabilize ($i/10)..."
    sleep 3
done

if [ "$HEALTH_STATUS" != "ok" ]; then
    echo "❌ Health Check FAILED. Rolling back environment variables..."
    sed -i 's/ENV_NAME=prod/ENV_NAME=staging/' "$STAGING_ENV"
    sed -i 's/DATABASE_URL=.*myheadwave/DATABASE_URL=postgresql:\/\/myheadwave:WespSW25xl9ESnNgRD3A@db:5432\/myheadwave_staging/' "$STAGING_ENV"
    docker compose -f "$HOSTING_DIR/docker-compose.yml" up -d "$STAGING_SERVICE"
    exit 1
fi

# -------------------------------------------------------------------------
# STEP 3: Nginx Swap (Zero Downtime Cutover)
# -------------------------------------------------------------------------
echo "📝 Rewriting Nginx upstream pointers and root paths..."
# Swap the server names in the upstream blocks
sed -i "s/server $LIVE_CONTAINER:3000;/server TEMP_HOLDER:3000;/" "$NGINX_CONF"
sed -i "s/server $STAGING_CONTAINER:3000;/server $LIVE_CONTAINER:3000;/" "$NGINX_CONF"
sed -i "s/server TEMP_HOLDER:3000;/server $STAGING_CONTAINER:3000;/" "$NGINX_CONF"

# Swap the static root paths
sed -i 's|html/live|html/TEMP_ROOT|g' "$NGINX_CONF"
sed -i 's|html/staging|html/live|g' "$NGINX_CONF"
sed -i 's|html/TEMP_ROOT|html/staging|g' "$NGINX_CONF"

echo "♻️ Reloading Nginx..."
docker exec myheadwave-router nginx -s reload

echo "🎉 Production traffic successfully cut over to $STAGING_CONTAINER"

# -------------------------------------------------------------------------
# STEP 4: Downgrade Old Production to Staging
# -------------------------------------------------------------------------
echo "🔄 Downgrading $LIVE_SERVICE to Staging role..."
sed -i 's/ENV_NAME=prod/ENV_NAME=staging/' "$LIVE_ENV"
sed -i 's/DATABASE_URL=.*myheadwave/DATABASE_URL=postgresql:\/\/myheadwave:WespSW25xl9ESnNgRD3A@db:5432\/myheadwave_staging/' "$LIVE_ENV"

echo "♻️ Recreating $LIVE_SERVICE..."
docker compose -f "$HOSTING_DIR/docker-compose.yml" up -d "$LIVE_SERVICE"

echo "♻️ Final Nginx reload..."
docker exec myheadwave-router nginx -s reload

# Update state file
NEW_LIVE=$STAGING_CONTAINER
NEW_STAGING=$LIVE_CONTAINER

echo "# Active Staging Environment" > "$STATE_FILE"
echo "The current BACKUP containing the staging environment is: **$NEW_STAGING**" >> "$STATE_FILE"
echo "" >> "$STATE_FILE"
echo "The current ACTIVE live production container is: **$NEW_LIVE**" >> "$STATE_FILE"

echo "✅ Environment swap complete."
echo "📊 New state: LIVE is [$NEW_LIVE], STAGING is [$NEW_STAGING]"
