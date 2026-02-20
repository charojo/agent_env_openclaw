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
    docker compose -f dist/compose/docker-compose.yml build
    echo "🚀 Starting OpenClaw interactively (onboarding)..."
    docker compose -f dist/compose/docker-compose.yml run --rm gateway openclaw onboard
else
    docker-compose -f dist/compose/docker-compose.yml build
    echo "🚀 Starting OpenClaw interactively (onboarding)..."
    docker-compose -f dist/compose/docker-compose.yml run --rm gateway openclaw onboard
fi
