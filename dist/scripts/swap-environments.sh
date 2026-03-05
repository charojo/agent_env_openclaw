#!/bin/bash
set -e

# Swap Environments Script (Blue/Green Deployment)
# This script instantly swaps the blue and green environments by rewriting
# the Nginx routing rules and hot-reloading the web server.
#
# Usage: ./swap-environments.sh [--force] [--keep-latest]

FORCE=false
KEEP_LATEST=false

for arg in "$@"; do
  case $arg in
    --force) FORCE=true ;;
    --keep-latest) KEEP_LATEST=true ;;
  esac
done

echo "🔄 Initiating Blue/Green Environment Swap..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

NGINX_CONF="upstream/openclaw_data/workspace-main/wave-incubator/hosting/nginx/conf.d/default.conf"
STATE_FILE="upstream/openclaw_data/workspace-main/active_staging.md"

if [ ! -f "$NGINX_CONF" ]; then
    echo "❌ Error: Nginx configuration not found at $NGINX_CONF"
    exit 1
fi

# Determine current state based on what's serving live proxy
CURRENT_LIVE_WEB=""
CURRENT_BACKUP_WEB=""

if grep -q "proxy_pass http://website-green-app:3000;" "$NGINX_CONF"; then
    CURRENT_LIVE_WEB="website-green-app"
    CURRENT_BACKUP_WEB="website-blue-app"
    LIVE_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_green"
    BACKUP_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_blue"
else
    CURRENT_LIVE_WEB="website-blue-app"
    CURRENT_BACKUP_WEB="website-green-app"
    LIVE_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_blue"
    BACKUP_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_green"
fi

echo "📊 Current state: LIVE is [$CURRENT_LIVE_WEB], STAGING (Backup) is [$CURRENT_BACKUP_WEB]"

# -------------------------------------------------------------------------
# STEP 1: Conflict Detection (Production vs Staging)
# -------------------------------------------------------------------------
echo "🔍 Checking for newer files in Production ($CURRENT_LIVE_WEB)..."

CONFLICTS=false
NEWER_FILES=()

# Find files in LIVE that are newer than their counterparts in BACKUP
# Ignoring node_modules, .next, .git
while IFS= read -r live_file; do
    rel_path=${live_file#$LIVE_DIR/}
    backup_file="$BACKUP_DIR/$rel_path"
    
    if [ -f "$backup_file" ]; then
        if [ "$live_file" -nt "$backup_file" ]; then
            NEWER_FILES+=("$rel_path")
            CONFLICTS=true
        fi
    fi
done < <(find "$LIVE_DIR" -type f -not -path "*/node_modules/*" -not -path "*/.next/*" -not -path "*/.git/*")

if [ "$CONFLICTS" = true ]; then
    echo "⚠️  WARNING: Found ${#NEWER_FILES[@]} files in PRODUCTION that are newer than in STAGING:"
    for f in "${NEWER_FILES[@]:0:5}"; do echo "   - $f"; done
    if [ ${#NEWER_FILES[@]} -gt 5 ]; then echo "   ... and $(( ${#NEWER_FILES[@]} - 5 )) more."; fi
    
    if [ "$KEEP_LATEST" = true ]; then
        echo "💡 --keep-latest detected. Syncing newer production files to staging before swap..."
        for f in "${NEWER_FILES[@]}"; do
            cp "$LIVE_DIR/$f" "$BACKUP_DIR/$f"
        done
        echo "✅ Staging updated with latest production changes."
    elif [ "$FORCE" = true ]; then
        echo "💡 --force detected. Proceeding with swap despite newer production files (THEY WILL BE OVERWRITTEN)."
    else
        echo "❌ Swapping would overwrite newer production changes. Use --force or --keep-latest to proceed."
        exit 1
    fi
else
    echo "✅ No newer files found in Production. Safe to swap."
fi

# -------------------------------------------------------------------------
# STEP 2: Perform Swap
# -------------------------------------------------------------------------
echo "📝 Rewriting Nginx routing rules..."

# 3-way swap for static HTML roots
sed -i 's|html/live|html/TEMP_ROOT|g' "$NGINX_CONF"
sed -i 's|html/staging|html/live|g' "$NGINX_CONF"
sed -i 's|html/TEMP_ROOT|html/staging|g' "$NGINX_CONF"

# 3-way swap for proxy upstreams
sed -i "s|http://$CURRENT_LIVE_WEB:3000;|http://TEMP_UPSTREAM:3000;|g" "$NGINX_CONF"
sed -i "s|http://$CURRENT_BACKUP_WEB:3000;|http://$CURRENT_LIVE_WEB:3000;|g" "$NGINX_CONF"
sed -i "s|http://TEMP_UPSTREAM:3000;|http://$CURRENT_BACKUP_WEB:3000;|g" "$NGINX_CONF"

echo "🔍 Testing Nginx configuration..."
if docker exec myheadwave-router nginx -t > /dev/null 2>&1; then
    echo "♻️ Configuration is valid. Hot-reloading Nginx..."
    docker exec myheadwave-router nginx -s reload
    
    # Save the new state
    NEW_LIVE=$CURRENT_BACKUP_WEB
    NEW_STAGING=$CURRENT_LIVE_WEB
    NEW_LIVE_DIR=$BACKUP_DIR
    NEW_STAGING_DIR=$LIVE_DIR

    echo "# Active Staging Environment" > "$STATE_FILE"
    echo "The current BACKUP containing the staging environment is: **$NEW_STAGING**" >> "$STATE_FILE"
    echo "" >> "$STATE_FILE"
    echo "The current ACTIVE live production container is: **$NEW_LIVE**" >> "$STATE_FILE"
    
    echo "🎉 Environments swapped successfully! (Zero downtime)"
    echo "📊 New state: LIVE is [$NEW_LIVE], STAGING is [$NEW_STAGING]"
    
    # -------------------------------------------------------------------------
    # STEP 3: Sync new production back to new staging base
    # -------------------------------------------------------------------------
    echo "🔄 Syncing new Production back to new Staging base ($NEW_STAGING)..."
    rsync -av --delete --exclude 'node_modules' --exclude '.next' --exclude '.git' "$NEW_LIVE_DIR/" "$NEW_STAGING_DIR/"
    echo "✅ New staging environment is now an exact copy of Production. Ready for modifications."
    
else
    echo "❌ Nginx configuration test failed! Rolling back configurations..."
    # Config rollback (simplified)
    git checkout "$NGINX_CONF"
    exit 1
fi
