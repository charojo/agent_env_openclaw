#!/bin/bash
# setup-marketing-tools.sh
# Run this on the host to ensure marketing tools are installed and configured in the container.

CONTAINER="compose-gateway-1"
GO_VERSION="1.24.0"
GO_TAR="go${GO_VERSION}.linux-amd64.tar.gz"

echo "🔍 Checking status of $CONTAINER..."
if ! docker ps | grep -q "$CONTAINER"; then
    echo "❌ Container $CONTAINER is not running. Start it first with ./dist/scripts/run.sh"
    exit 1
fi

echo "🔍 Verifying Go installation..."
docker exec -u node "$CONTAINER" bash -c "
    if ! go version 2>/dev/null | grep -q 'go1.24'; then
        echo '❌ Go 1.24 NOT found in container. Please rebuild with build.sh'
        exit 1
    else
        echo '✅ Go 1.24 is available.'
    fi
"

echo "📰 Verifying blogwatcher..."
docker exec -u node "$CONTAINER" bash -c "
    if ! command -v blogwatcher &> /dev/null; then
        echo '❌ blogwatcher NOT found in container. Please rebuild with build.sh'
        exit 1
    else
        echo '✅ blogwatcher is available.'
    fi
"

echo "🧾 Ensuring summarize is available..."
docker exec -u node "$CONTAINER" bash -c "
    if ! command -v summarize &> /dev/null; then
        echo '❌ summarize not found in container. Please rebuild with build.sh'
        exit 1
    else
        echo '✅ summarize is available.'
    fi
"

echo "🔄 Re-initializing marketing feeds and cron jobs..."
# The scripts are executed securely inside the container to prevent host-side RAM spikes
# We use the pre-installed 'tsx' command instead of 'npx' for speed and hermeticity
docker exec -u node "$CONTAINER" bash -c "
    cd /app/data/workspace-main/scripts
    if [ -f 'sync-feeds.ts' ]; then
        tsx sync-feeds.ts
    fi
    if [ -f 'sync-crons.ts' ]; then
        tsx sync-crons.ts
    fi
"


echo "✨ All tools installed and synchronized!"
docker exec -u node "$CONTAINER" bash -c "
    go version
    tsx --version
"
echo "💡 Note: Tools and configurations are persistent across container restarts."
