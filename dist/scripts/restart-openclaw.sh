#!/bin/bash
set -e

# OpenClaw Distribution Restart Script
# This script restarts the distribution services.

echo "🔄 Restarting OpenClaw Distribution..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

if docker compose version >/dev/null 2>&1; then
    if ! docker compose -f dist/compose/docker-compose.yml ps | grep -q 'Up'; then
        echo "Containers not running. Starting them..."
        docker compose -f dist/compose/docker-compose.yml up -d
    else
        docker compose -f dist/compose/docker-compose.yml restart
    fi
else
    if ! docker-compose -f dist/compose/docker-compose.yml ps | grep -q 'Up'; then
        echo "Containers not running. Starting them..."
        docker-compose -f dist/compose/docker-compose.yml up -d
    else
        docker-compose -f dist/compose/docker-compose.yml restart
    fi
fi

echo "✅ OpenClaw restarted!"
if docker compose version >/dev/null 2>&1; then
    echo "Check logs with 'docker compose -f dist/compose/docker-compose.yml logs -f'"
else
    echo "Check logs with 'docker-compose -f dist/compose/docker-compose.yml logs -f'"
fi
