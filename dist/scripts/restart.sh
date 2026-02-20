#!/bin/bash
set -e

# OpenClaw Distribution Restart Script
# This script restarts the distribution services.

echo "🔄 Restarting OpenClaw Distribution..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

if docker compose version >/dev/null 2>&1; then
    docker compose -f dist/compose/docker-compose.yml restart
else
    docker-compose -f dist/compose/docker-compose.yml restart
fi

echo "✅ OpenClaw restarted!"
if docker compose version >/dev/null 2>&1; then
    echo "Check logs with 'docker compose -f dist/compose/docker-compose.yml logs -f'"
else
    echo "Check logs with 'docker-compose -f dist/compose/docker-compose.yml logs -f'"
fi
