#!/bin/bash
set -e

# OpenClaw Distribution Bootstrap Script
# This script initializes the environment and ensures submodules are ready.

echo "🚀 Starting OpenClaw Distribution Bootstrap..."

# 1. Initialize Submodules
echo "📦 Initializing submodules..."
git submodule update --init --recursive

# 2. Check Dependencies
echo "🔍 Checking dependencies..."
command -v docker >/dev/null 2>&1 || { echo >&2 "❌ Docker is required but not installed. Aborting."; exit 1; }

if docker compose version >/dev/null 2>&1; then
    DOCKER_COMPOSE_CMD="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
    DOCKER_COMPOSE_CMD="docker-compose"
else
    echo >&2 "❌ docker compose or docker-compose is required but not installed. Aborting."
    exit 1
fi
echo "Using: $DOCKER_COMPOSE_CMD"

# 3. Setup Configuration
echo "⚙️ Setting up initial configuration..."
if [ ! -f .env ]; then
    echo "Creating default .env file..."
    cat <<EOF > .env
# OpenClaw Distribution Configuration
OPENCLAW_VERSION=latest
PORT=3000
GATEWAY_URL=http://localhost:3000

# Persistence paths inside the container
OPENCLAW_DATA_DIR=/app/data
OPENCLAW_CONFIG_PATH=/app/data/openclaw.json
EOF
fi

# 4. Create local data directory
if [ -d upstream/openclaw_data ] && [ ! -w upstream/openclaw_data ]; then
    echo "⚠️ Warning: upstream/openclaw_data exists but is not writable. Attempting to fix..."
    # If we can't write, maybe we can rename it (if we own the parent)
    mv upstream/openclaw_data "upstream/openclaw_data_bak_$(date +%s)" || {
        echo "❌ Error: Could not rename non-writable upstream/openclaw_data. Please ensure your user has permissions to write to this directory."
        exit 1
    }
fi

if [ ! -d upstream/openclaw_data ]; then
    echo "Creating local upstream/openclaw_data directory..."
    mkdir -p upstream/openclaw_data
fi

# Ensure the directory is writable by the container's 'node' user (UID 1000)
# This is necessary for bind mounts where host permissions override image defaults.
chmod 777 upstream/openclaw_data

if [ ! -f dist/configs/gateway.env ]; then
    echo "Creating default gateway.env..."
    cat <<EOF > dist/configs/gateway.env
# Upstream OpenClaw Gateway Environment Variables
LOG_LEVEL=info
EOF
fi

echo "✅ Bootstrap complete! You can now run 'dist/scripts/run.sh' or 'docker-compose up'."
