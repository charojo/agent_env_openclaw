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
    $DC_CMD -f "$HOSTING_COMPOSE" down --remove-orphans || true
fi

echo "🧹 Cleaning up Zombie Node Processes on WSL2 Mirrored Ports..."
# Find any processes (usually Node.js instances left over from failures) holding the critical gateway ports
for PORT in 18789 18791 18792 9222; do
    PIDS=$(lsof -t -i:$PORT 2>/dev/null || true)
    if [ ! -z "$PIDS" ]; then
        echo "  ⚠️ Found zombie process(es) holding port $PORT (PIDs: $PIDS). Terminating..."
        kill -9 $PIDS 2>/dev/null || true
    fi
done

echo "✅ All services stopped and ports cleared cleanly!"
