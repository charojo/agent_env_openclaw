#!/bin/bash
set -e

# OpenClaw Distribution Stop Script
# This script cleanly stops all associated distribution and hosting services.

echo "⏹️ Stopping All Services..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

HOSTING_COMPOSE="upstream/openclaw_data/workspace-main/wave-incubator/hosting/docker-compose.yml"
DIST_COMPOSE="dist/compose/docker-compose.yml"

if docker compose version >/dev/null 2>&1; then
    DC_CMD="docker compose"
else
    DC_CMD="docker-compose"
fi

if [ -f "$DIST_COMPOSE" ]; then
    echo "⏹️ Stopping OpenClaw Distribution..."
    $DC_CMD -f "$DIST_COMPOSE" down
fi

if [ -f "$HOSTING_COMPOSE" ]; then
    echo "⏹️ Stopping Hosting Services..."
    $DC_CMD -f "$HOSTING_COMPOSE" down
fi

echo "✅ All services stopped cleanly!"
