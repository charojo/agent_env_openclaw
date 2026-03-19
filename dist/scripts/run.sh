#!/bin/bash
set -e

# OpenClaw Distribution Run Script
# This script starts all the project services (hosting and distribution).

echo "🚀 Starting OpenClaw Environment..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

HOSTING_COMPOSE="upstream/openclaw_data/workspace-main/wave-incubator/hosting/docker-compose.yml"
DIST_COMPOSE="dist/compose/docker-compose.yml"

# Handle arguments
CHECK_KEYS=false
RUN_VALIDATE=false
for arg in "$@"; do
    case $arg in
        --keys) CHECK_KEYS=true ;;
        --validate) RUN_VALIDATE=true ;;
    esac
done

echo "🧹 Running Pre-flight Cleanup..."
./dist/scripts/stop.sh

# Run bootstrap if configuration or data directory is missing
if [ ! -f .env ] || [ ! -f dist/configs/gateway.env ] || [ ! -d upstream/openclaw_data ]; then
    echo "⚠️ Configuration or data directory missing, running bootstrap first..."
    ./dist/scripts/bootstrap.sh
fi

# Ensure OpenClaw image exists, build if missing
if ! docker images compose-gateway:latest --quiet | grep -q . ; then
    echo "⚠️ OpenClaw image missing, building now..."
    ./dist/scripts/build.sh
fi

if docker compose version >/dev/null 2>&1; then
    DC_CMD="docker compose"
else
    DC_CMD="docker-compose"
fi

if [ -f "$HOSTING_COMPOSE" ]; then
    echo "🏗️ Starting Hosting Services..."
    # Make hosting non-blocking and clean up orphans from archived/commented services
    $DC_CMD -f "$HOSTING_COMPOSE" up -d --remove-orphans || echo "⚠️ Warning: Hosting services failed to start, skipping..."
fi

if [ -f "$DIST_COMPOSE" ]; then
    echo "⚙️ Starting OpenClaw Distribution..."
    $DC_CMD -f "$DIST_COMPOSE" up -d
fi

# Check MEMORY.md size and suggest pruning if too large
MEMORY_MD="upstream/openclaw_data/workspace-main/MEMORY.md"
if [ -f "$MEMORY_MD" ]; then
    SIZE_KB=$(du -k "$MEMORY_MD" | cut -f1)
    if [ "$SIZE_KB" -gt 30 ]; then
        echo "⚠️  WARNING: $MEMORY_MD is large (${SIZE_KB}KB). Consider running: node dist/scripts/prune-memory.js"
    fi
fi

echo "⏳ Waiting for gateway to be healthy..."
MAX_RETRIES=60
COUNT=0
# Standard optimization: check every 0.5s instead of 2s
while ! docker exec compose-gateway-1 openclaw gateway status 2>/dev/null | grep -q "RPC probe: ok"; do
    sleep 0.5
    COUNT=$((COUNT + 1))
    if [ $COUNT -ge $MAX_RETRIES ]; then
        echo "❌ Gateway failed to start within $((MAX_RETRIES / 2)) seconds."
        docker logs compose-gateway-1 | tail -n 20
        exit 1
    fi
    if (( COUNT % 4 == 0 )); then printf "."; fi
done
echo " Ready!"

# Standard optimization: Serializing non-critical setup in a background subshell
# This prevents RAM spikes caused by concurrent background tasks on a 16GB system
echo "🧠 Warming up embedding models and finalizing tools sequentially in background..."
nohup bash -c 'docker exec compose-gateway-1 bash -c "openclaw memory index > /proc/1/fd/1 2>&1" && ./dist/scripts/setup-marketing-tools.sh' > /home/chacker/warmup.log 2>&1 &
#(
#  docker exec compose-gateway-1 bash -c "openclaw memory index > /proc/1/fd/1 2>&1"
#  ./dist/scripts/setup-marketing-tools.sh
#) &

if [ "$CHECK_KEYS" = true ]; then
    echo ""
    echo "� Probing API keys and OAuth status..."
    # Reuse parts of validate_agent_servers for key checks
    docker exec compose-gateway-1 openclaw models status --probe --probe-provider minimax
    docker exec compose-gateway-1 openclaw models status --probe --probe-provider minimax-portal
fi

if [ "$RUN_VALIDATE" = true ]; then
    echo ""
    echo "🔍 Running full post-start validation..."
    ./dist/scripts/validate_agent_servers.sh
fi

echo ""
echo "✅ OpenClaw Environment is running!"
echo ""
echo "📋 Summary (background tasks may still be finalizing):"
echo "  Persisted (host volume): configs, auth tokens, workspaces"
echo "  Reinstalled (container): Go, blogwatcher, summarize, cron jobs"
echo ""
echo "Check distribution logs with '$DC_CMD -f dist/compose/docker-compose.yml logs -f'"
echo "Check hosting logs with '$DC_CMD -f $HOSTING_COMPOSE logs -f'"
