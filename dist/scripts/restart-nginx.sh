#!/bin/bash
set -e

# MyHeadWave LLC Service Restart Script
# This script rebuilds and restarts all core services.

echo "🔄 Rebuilding and restarting services..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

COMPOSE_FILE="upstream/openclaw_data/workspace-main/wave-incubator/hosting/docker-compose.yml"

if [ ! -f "$COMPOSE_FILE" ]; then
    echo "❌ Error: Docker Compose file not found at $COMPOSE_FILE"
    exit 1
fi

ENV_ARG=$1
TARGET_SERVICES=""

if [ "$ENV_ARG" == "staging" ]; then
    echo "🏗️ Target: Staging only"
    TARGET_SERVICES="myheadwave-staging"
elif [ "$ENV_ARG" == "prod" ]; then
    echo "🏗️ Target: Production only"
    TARGET_SERVICES="myheadwave"
else
    echo "🏗️ Target: All services"
fi

if docker compose version >/dev/null 2>&1; then
    docker compose -f "$COMPOSE_FILE" up -d --build --remove-orphans $TARGET_SERVICES
    echo "🔄 Restarting Nginx Webserver..."
    docker compose -f "$COMPOSE_FILE" restart nginx
else
    docker-compose -f "$COMPOSE_FILE" up -d --build --remove-orphans $TARGET_SERVICES
    echo "🔄 Restarting Nginx Webserver..."
    docker-compose -f "$COMPOSE_FILE" restart nginx
fi

echo "✅ All services rebuilt and restarted!"
