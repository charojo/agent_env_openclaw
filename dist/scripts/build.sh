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

$DOCKER_COMPOSE_CMD -f dist/compose/docker-compose.yml build

if [ "$1" != "--no-onboard" ]; then
    echo "🚀 Starting OpenClaw interactively (onboarding)..."
    $DOCKER_COMPOSE_CMD -f dist/compose/docker-compose.yml run --rm gateway openclaw onboard
else
    echo "⏭️  Skipping interactive onboarding as requested."
fi
