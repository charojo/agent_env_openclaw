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
if [ -d upstream/openclaw_data ]; then
    echo "📂 upstream/openclaw_data directory exists."
else
    echo "Creating local upstream/openclaw_data directory..."
    mkdir -p upstream/openclaw_data
fi

# Ensure the directory is writable by the container's 'node' user (UID 1000)
# This is necessary for bind mounts where host permissions override image defaults.
echo "🔐 Ensuring correct permissions for upstream/openclaw_data..."
chmod 777 upstream/openclaw_data || echo "⚠️ Warning: Could not set permissions on upstream/openclaw_data."

if [ ! -f dist/configs/gateway.env ]; then
    echo "Creating default gateway.env..."
    cat <<EOF > dist/configs/gateway.env
# Upstream OpenClaw Gateway Environment Variables
LOG_LEVEL=info
EOF
fi

# 5. Ensure all package.json files have a name (required by pnpm)
echo "🏷️  Ensuring all package.json files have names..."
find . -name "package.json" -not -path "*/node_modules/*" | while read -r pkg; do
    if ! jq -e 'has("name")' "$pkg" > /dev/null; then
        dir_name=$(basename "$(dirname "$(realpath "$pkg")")")
        safe_name=$(echo "$dir_name" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-h0-9-]/-/g')
        echo "   Adding name '$safe_name' to $pkg"
        tmp=$(mktemp)
        jq --arg name "$safe_name" '. = {name: $name} + .' "$pkg" > "$tmp" && mv "$tmp" "$pkg"
    fi
done

echo "✅ Bootstrap complete! You can now run 'dist/scripts/run.sh' or 'docker-compose up'."
