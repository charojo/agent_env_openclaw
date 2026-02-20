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

if docker compose version >/dev/null 2>&1; then
    docker compose -f dist/compose/docker-compose.yml up -d
else
    docker-compose -f dist/compose/docker-compose.yml up -d
fi

echo "✅ OpenClaw is running!"
if docker compose version >/dev/null 2>&1; then
    echo "Check logs with 'docker compose -f dist/compose/docker-compose.yml logs -f'"
else
    echo "Check logs with 'docker-compose -f dist/compose/docker-compose.yml logs -f'"
fi
