#!/bin/bash
set -e

# OpenClaw Distribution Stop Script
# This script stops the distribution services.

echo "⏹️ Stopping OpenClaw Distribution..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

if docker compose version >/dev/null 2>&1; then
    docker compose -f dist/compose/docker-compose.yml down
else
    docker-compose -f dist/compose/docker-compose.yml down
fi

echo "✅ OpenClaw stopped!"
