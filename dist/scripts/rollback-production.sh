#!/bin/bash
set -e

# Rollback Production (Blue) to a previous snapshot

CONFIRM=false
SNAPSHOT_TARGET=""

for arg in "$@"; do
  case $arg in
    --confirm) CONFIRM=true ;;
    --target=*) SNAPSHOT_TARGET="${arg#*=}" ;;
  esac
done

PROJECT_ROOT="$(dirname "$0")/../.."
cd "$PROJECT_ROOT"

SNAPSHOT_BASE="upstream/openclaw_data/snapshots"
PROD_DIR="upstream/openclaw_data/matrix-web/projects/website_blue"
HOSTING_DIR="upstream/openclaw_data/workspace-main/wave-incubator/hosting"
AUDIT_LOG="upstream/openclaw_data/workspace-main/deployment_audit.log"

if [ ! -d "$SNAPSHOT_BASE" ]; then
    echo "❌ Error: No snapshots found at $SNAPSHOT_BASE"
    exit 1
fi

# List snapshots if no target provided
if [ -z "$SNAPSHOT_TARGET" ]; then
    echo "📜 Available Snapshots:"
    ls -1 "$SNAPSHOT_BASE"
    echo ""
    echo "To rollback, run: ./dist/scripts/rollback-production.sh --target=[dir_name] --confirm"
    exit 0
fi

if [ "$CONFIRM" != "true" ]; then
    echo "⚠️  WARNING: You are about to rollback PRODUCTION to snapshot: $SNAPSHOT_TARGET"
    echo "Usage: ./dist/scripts/rollback-production.sh --target=$SNAPSHOT_TARGET --confirm"
    exit 1
fi

TARGET_PATH="$SNAPSHOT_BASE/$SNAPSHOT_TARGET"
if [ ! -d "$TARGET_PATH" ]; then
    echo "❌ Error: Snapshot $SNAPSHOT_TARGET does not exist."
    exit 1
fi

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
echo "⏪ Initiating Rollback to $SNAPSHOT_TARGET [$TIMESTAMP]..."

# 1. Rollback Code
echo "🔄 Step 1: Reverting production code..."
rsync -a --delete "$TARGET_PATH/" "$PROD_DIR/"
echo "✅ Code reverted."

# 2. Restart Production
echo "♻️ Step 2: Restarting website-blue..."
cd "$HOSTING_DIR"
docker compose up -d website-blue
cd "$PROJECT_ROOT"

# 3. Health Check
echo "🔍 Step 3: Verifying Production Health (Port 80)..."
for i in {1..5}; do
    HEALTH_STATUS=$(curl -s http://localhost/api/health | jq -r '.status' 2>/dev/null || echo "offline")
    if [ "$HEALTH_STATUS" == "ok" ]; then
        echo "✅ Production RESTORED and stable!"
        break
    fi
    echo "  ...waiting ($i/5)..."
    sleep 3
done

# Audit Log
echo "[$TIMESTAMP] ROLLBACK - Reverted to $SNAPSHOT_TARGET (Status: $HEALTH_STATUS)" >> "$AUDIT_LOG"
echo "🎉 Rollback complete."
