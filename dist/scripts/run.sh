#!/bin/bash
set -e

# OpenClaw Distribution Run Script
# This script starts the distribution services.

echo "🚀 Starting OpenClaw Distribution..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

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
    docker compose -f dist/compose/docker-compose.yml up -d
else
    docker-compose -f dist/compose/docker-compose.yml up -d
fi

echo "⏳ Waiting for gateway to be healthy..."
MAX_RETRIES=30
COUNT=0
while ! docker exec compose-gateway-1 openclaw gateway status 2>/dev/null | grep -q "RPC probe: ok"; do
    sleep 2
    COUNT=$((COUNT + 1))
    if [ $COUNT -ge $MAX_RETRIES ]; then
        echo "❌ Gateway failed to start within $((MAX_RETRIES * 2)) seconds."
        docker logs compose-gateway-1 | tail -n 20
        exit 1
    fi
    printf "."
done
echo " Ready!"

echo "🧠 Warming up embedding models (sequentially to prevent race conditions)..."
docker exec compose-gateway-1 openclaw memory index

echo "🛠️ Ensuring marketing tools are installed..."
./dist/scripts/setup-marketing-tools.sh

# Check for Minimax OAuth status and print reminder if needed
if docker exec compose-gateway-1 command -v openclaw &> /dev/null; then
    AUTH_STATUS=$(docker exec compose-gateway-1 openclaw models status --json | jq -r '.profiles.providers[] | select(.provider=="minimax-portal") | .status' 2>/dev/null)
    if [ "$AUTH_STATUS" != "ok" ]; then
        echo ""
        echo "⚠️  Minimax Coding Agent (OAuth) is NOT authorized."
        echo "👉 Run: docker exec -it compose-gateway-1 openclaw models auth login --profile minimax-portal:default"
        echo ""
    fi
fi

echo ""
echo "🔍 Running post-start validation..."
./dist/scripts/validate_agent_servers.sh

echo ""
echo "✅ OpenClaw is running and validated!"
echo ""
echo "📋 Summary:"
echo "  Persisted (host volume): configs, auth tokens, workspaces"
echo "  Reinstalled (container): Go, blogwatcher, summarize, cron jobs"
echo ""
if docker compose version >/dev/null 2>&1; then
    echo "Check logs with 'docker compose -f dist/compose/docker-compose.yml logs -f'"
else
    echo "Check logs with 'docker-compose -f dist/compose/docker-compose.yml logs -f'"
fi
