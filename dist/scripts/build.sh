#!/bin/bash
set -e

# OpenClaw Distribution Build Script
# This script builds the docker images for the distribution.

echo "🔨 Building OpenClaw Distribution..."

# Ensure we are in the project root
cd "$(dirname "$0")/../.."

# Run bootstrap if .env or gateway.env doesn't exist
if [ ! -f .env ] || [ ! -f dist/configs/gateway.env ]; then
    echo "⚠️ Environment configuration missing, running bootstrap first..."
    ./dist/scripts/bootstrap.sh
fi

# Check if docker buildx is functional. 
# Some environments have a broken registration or missing plugin that causes fork/exec errors.
if ! docker buildx version >/dev/null 2>&1; then
    echo "⚠️  docker buildx not found or broken. Falling back to legacy builder (DOCKER_BUILDKIT=0)."
    export DOCKER_BUILDKIT=0
fi

if docker compose version >/dev/null 2>&1; then
    DOCKER_COMPOSE_CMD="docker compose"
else
    DOCKER_COMPOSE_CMD="docker-compose"
fi

# Install marketing workspace dependencies if present
if [ -d upstream/openclaw_data/workspace-main/marketing ]; then
    if [ ! -d upstream/openclaw_data/workspace-main/marketing/node_modules ] || [ upstream/openclaw_data/workspace-main/marketing/package.json -nt upstream/openclaw_data/workspace-main/marketing/node_modules ]; then
        echo "📦 Installing marketing workspace dependencies..."
        cd upstream/openclaw_data/workspace-main/marketing && npm install && cd - >/dev/null
    else
        echo "⏭️  Skipping marketing workspace dependencies (up to date)."
    fi
fi

echo "⚙️  Building Docker images (gateway)..."
docker build --progress plain -f dist/Dockerfile.source -t compose-gateway:latest .
echo "✅ Build complete."

# Check if we should do onboarding (has a TTY and --onboard is passed)
if [ "$1" == "--onboard" ] && [ -t 0 ]; then
    echo "🚀 Starting OpenClaw interactively..."
    $DOCKER_COMPOSE_CMD -f dist/compose/docker-compose.yml run --rm gateway openclaw onboard
else
    echo "⏭️  Skipping interactive onboarding."
fi
