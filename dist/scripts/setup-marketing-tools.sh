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

echo "🚀 Installing Go $GO_VERSION..."
docker exec -u root "$CONTAINER" bash -c "
    if ! go version 2>/dev/null | grep -q 'go1.24'; then
        echo '📥 Downloading Go $GO_VERSION...'
        curl -sSL -o /tmp/$GO_TAR https://go.dev/dl/$GO_TAR
        echo '📦 Extracting Go...'
        rm -rf /usr/local/go && tar -C /usr/local -xzf /tmp/$GO_TAR
        rm /tmp/$GO_TAR
        ln -sf /usr/local/go/bin/go /usr/local/bin/go
        echo '✅ Go $GO_VERSION installed.'
    else
        echo '✅ Go 1.24 is already installed.'
    fi
"

echo "🔧 Fixing permissions for node user..."
docker exec -u root "$CONTAINER" bash -c "
    mkdir -p /home/node/.cache /home/node/go
    chown -R node:node /home/node/.cache /home/node/go
"

echo "📰 Installing blogwatcher..."
docker exec -u node "$CONTAINER" bash -c "
    export GOPATH=\$HOME/go
    export PATH=\$PATH:/usr/local/go/bin:\$GOPATH/bin
    if ! command -v blogwatcher &> /dev/null; then
        echo '📥 Installing blogwatcher via go install...'
        go install github.com/Hyaxia/blogwatcher/cmd/blogwatcher@latest
        echo '✅ blogwatcher installed.'
    else
        echo '✅ blogwatcher is already installed.'
    fi
"

echo "🧾 Ensuring summarize is available..."
docker exec -u node "$CONTAINER" bash -c "
    if ! npx summarize --version &> /dev/null; then
        echo '❌ summarize not found in container. Please rebuild with build.sh'
        exit 1
    else
        echo '✅ summarize is available.'
    fi
"

echo "🔄 Re-initializing marketing feeds and cron jobs..."
# Note: We run these on the host since they use npx/tsx and talk to Docker
cd "$(dirname "$0")/../../upstream/openclaw_data/workspace-main/scripts"

if [ -f "sync-feeds.ts" ]; then
    npx -y tsx sync-feeds.ts
fi

if [ -f "sync-crons.ts" ]; then
    npx -y tsx sync-crons.ts
fi


echo "✨ All tools installed and synchronized!"
docker exec -u node "$CONTAINER" bash -c "
    export PATH=\$PATH:/usr/local/go/bin:/home/node/go/bin
    go version
    npx summarize --version
"
echo "💡 Note: Tools and configurations are persistent across container restarts."
