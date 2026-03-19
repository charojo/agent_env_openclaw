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

# Ensure docker buildx is available (required for efficient builds)
if ! docker buildx version >/dev/null 2>&1; then
    echo "❌ docker buildx not found or broken. BuildKit is required to prevent I/O spikes. Aborting."
    exit 1
fi


if docker compose version >/dev/null 2>&1; then
    DOCKER_COMPOSE_CMD="docker compose"
else
    DOCKER_COMPOSE_CMD="docker-compose"
fi

# Install marketing workspace dependencies via a temporary container to preserve host hermeticity
if [ -d upstream/openclaw_data/workspace-main/marketing ]; then
    if [ ! -d upstream/openclaw_data/workspace-main/marketing/node_modules ] || [ upstream/openclaw_data/workspace-main/marketing/package.json -nt upstream/openclaw_data/workspace-main/marketing/node_modules ]; then
        echo "📦 Installing marketing workspace dependencies via container..."
        docker run --rm -v "$(pwd)/upstream:/app/upstream" -w /app/upstream/openclaw_data/workspace-main/marketing node:22 bash -c "corepack enable && pnpm install"
    else
        echo "⏭️  Skipping marketing workspace dependencies (up to date)."
    fi
fi

# Handle arguments
FORCE_REBUILD=""
for arg in "$@"; do
    case $arg in
        --force) FORCE_REBUILD="--no-cache" ;;
    esac
done

echo "⚙️  Building Docker images (gateway)..."
docker build $FORCE_REBUILD --progress plain -f dist/Dockerfile.source -t compose-gateway:latest .
echo "✅ Build complete."

echo "🧹 Pruning dangling Docker layers and BuildKit cache to save space..."
docker image prune -f
docker builder prune -f

# Check if we should do onboarding (has a TTY and --onboard is passed)
if [ "$1" == "--onboard" ] && [ -t 0 ]; then
    echo "🚀 Starting OpenClaw interactively..."
    $DOCKER_COMPOSE_CMD -f dist/compose/docker-compose.yml run --rm gateway openclaw onboard
else
    echo "⏭️  Skipping interactive onboarding."
fi
