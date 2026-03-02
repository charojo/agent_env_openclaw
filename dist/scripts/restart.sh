#!/bin/bash
set -e

# MyHeadWave LLC & OpenClaw Service Restart Script
# This script consolidates restarting of core services, gateways, and distribution services.

echo "🔄 Rebuilding and restarting services..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

HOSTING_COMPOSE="upstream/openclaw_data/workspace-main/wave-incubator/hosting/docker-compose.yml"
DIST_COMPOSE="dist/compose/docker-compose.yml"

if [ ! -f "$HOSTING_COMPOSE" ]; then
    echo "❌ Error: Docker Compose file not found at $HOSTING_COMPOSE"
    exit 1
fi

ENV_ARG=$1

# Helper for docker compose vs docker-compose
if docker compose version >/dev/null 2>&1; then
    DC_CMD="docker compose"
else
    DC_CMD="docker-compose"
fi

restart_nginx() {
    echo "🔄 Restarting Nginx Webserver..."
    $DC_CMD -f "$HOSTING_COMPOSE" restart nginx
}

restart_blue() {
    echo "🏗️ Target: Blue only"
    $DC_CMD -f "$HOSTING_COMPOSE" up -d --build --remove-orphans website-blue
    restart_nginx
}

restart_green() {
    echo "🏗️ Target: Green only"
    $DC_CMD -f "$HOSTING_COMPOSE" up -d --build --remove-orphans website-green
    restart_nginx
}

restart_gateways() {
    echo "🔄 Restarting all running gateways..."
    # Find containers with 'gateway' in their name
    GATEWAYS=$(docker ps -a --format "{{.Names}}" | grep gateway || true)
    
    if [ -n "$GATEWAYS" ]; then
        for gw in $GATEWAYS; do
            echo "   Restarting gateway: $gw"
            docker restart "$gw"
        done
    else
        echo "   No gateways currently running to restart."
    fi
}

restart_dist() {
    echo "🔄 Restarting OpenClaw Distribution..."
    if ! $DC_CMD -f "$DIST_COMPOSE" ps | grep -q 'Up'; then
        echo "   Containers not running. Starting them..."
        $DC_CMD -f "$DIST_COMPOSE" up -d
    else
        $DC_CMD -f "$DIST_COMPOSE" restart
    fi
}

if [ -z "$ENV_ARG" ]; then
    echo "🏗️ Target: All services"
    $DC_CMD -f "$HOSTING_COMPOSE" up -d --build --remove-orphans
    restart_nginx
    restart_dist
    restart_gateways
elif [[ "$ENV_ARG" == "nginx" ]]; then
    restart_nginx
elif [[ "$ENV_ARG" == "blue" ]]; then
    restart_blue
elif [[ "$ENV_ARG" == "green" ]]; then
    restart_green
else
    echo "❌ Unknown parameter: $ENV_ARG"
    echo "Valid parameters are: nginx, blue, green (or leave empty to restart all)"
    exit 1
fi

echo "✅ Restart process completed!"
