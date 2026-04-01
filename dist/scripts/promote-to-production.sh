#!/bin/bash
set -e

# Promote Staging (Green) to Production (Blue)
# Safety guards: Pre-flight check, Auto-snapshot, Confirmation required, Audit logging.

CONFIRM=false
for arg in "$@"; do
  case $arg in
    --confirm) CONFIRM=true ;;
  esac
done

if [ "$CONFIRM" != "true" ]; then
    echo "⚠️  WARNING: You are about to promote STAGING (Port 8080) to PRODUCTION (Port 80)."
    echo "This will overwrite the current production code in website-blue."
    echo ""
    echo "Usage: ./dist/scripts/promote-to-production.sh --confirm"
    exit 1
fi

PROJECT_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$PROJECT_ROOT"

HOSTING_DIR="upstream/openclaw_data/workspace-main/wave-incubator/hosting"
STAGING_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_green"
PROD_DIR="upstream/openclaw_data/workspace-main/matrix-web/projects/website_blue"
SNAPSHOT_BASE="upstream/openclaw_data/snapshots"
AUDIT_LOG="upstream/openclaw_data/workspace-main/deployment_audit.log"

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
SNAPSHOT_DIR="$SNAPSHOT_BASE/prod_backup_$TIMESTAMP"

mkdir -p "$SNAPSHOT_BASE"
echo "🚀 Starting Promotion Sequence [$TIMESTAMP]..."

# 1. Pre-flight Health Check on Staging
echo "🔍 Step 1: Checking Staging Health (Port 8080)..."
HEALTH_STATUS=$(curl -s http://localhost:8080/api/health | jq -r '.status' 2>/dev/null || echo "offline")
if [ "$HEALTH_STATUS" != "ok" ]; then
    echo "❌ ABORT: Staging is not healthy. Promotion cancelled."
    exit 1
fi
echo "✅ Staging is healthy."

# 2. Auto-snapshot of Current Production
echo "📸 Step 2: Creating Production Snapshot..."
if [ -d "$PROD_DIR" ]; then
    cp -r "$PROD_DIR" "$SNAPSHOT_DIR"
    echo "✅ Snapshot created at $SNAPSHOT_DIR"
else
    echo "⚠️  Production directory not found, skipping snapshot."
fi

# 3. Promote Code
echo "🔄 Step 3: Promoting Staging code to Production..."
# We use rsync to ensure we don't copy node_modules or .next if possible, 
# but for simplicity and safety in this environment, we'll copy the source.
# Note: website_blue should keep its blue.env.
rsync -a --exclude='.next' --exclude='node_modules' --exclude='.env' "$STAGING_DIR/" "$PROD_DIR/"
echo "✅ Project code promoted."

# 3c. Update Dependencies in Production
echo "📦 Step 3c: Installing Dependencies in Production..."
(cd "$PROD_DIR" && npm install --no-audit --no-fund)
echo "✅ Dependencies updated."

# 3b. Promote Static Files (Nginx)
echo "🔄 Step 3b: Promoting Static Files (Nginx)..."
STAGING_HTML="$HOSTING_DIR/nginx/html/staging"
PROD_HTML="$HOSTING_DIR/nginx/html/live"
if [ -d "$STAGING_HTML" ]; then
    rsync -a --delete "$STAGING_HTML/" "$PROD_HTML/"
    echo "✅ Static files promoted."
else
    echo "⚠️  Staging HTML directory not found, skipping static promotion."
fi

# 4. Restart Production to Pick Up Changes
echo "♻️ Step 4: Restarting website-blue..."
cd "$HOSTING_DIR"
docker compose up -d website-blue
cd "$PROJECT_ROOT"

# 5. Post-deployment Health Check
echo "🔍 Step 5: Verifying Production Health (Port 80)..."
# Wait for container to stabilize
for i in {1..5}; do
    HEALTH_STATUS=$(curl -s http://localhost/api/health | jq -r '.status' 2>/dev/null || echo "offline")
    if [ "$HEALTH_STATUS" == "ok" ]; then
        echo "✅ Production is STABLE!"
        break
    fi
    echo "  ...waiting ($i/5)..."
    sleep 3
done

if [ "$HEALTH_STATUS" != "ok" ]; then
    echo "🚨 CRITICAL: Production failed health check! INITIATING AUTO-ROLLBACK..."
    rsync -a --delete "$SNAPSHOT_DIR/" "$PROD_DIR/"
    cd "$HOSTING_DIR"
    docker compose up -d website-blue
    cd "$PROJECT_ROOT"
    echo "⏪ Rollback complete. Please check logs."
    echo "[$TIMESTAMP] FAILED - Auto-rolled back" >> "$AUDIT_LOG"
    exit 1
fi

# Log success
echo "[$TIMESTAMP] SUCCESS - Promoted staging to production" >> "$AUDIT_LOG"
echo "🎉 Promotion SUCCESSFUL!"
