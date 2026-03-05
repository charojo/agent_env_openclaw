#!/bin/bash
## @DOC Provide access to the openclaw CLI running inside the compose-gateway-1 container
# Usage: ./dist/scripts/openclaw.sh <command> <args>

# Ensure we're in the project root or adjust path if script is run from scripts/
# But for simplicity, we assume running from project root or relative path works for compose file

# Fallback to absolute path or relative from script location if needed
SCRIPT_DIR="$( cd "$( dirname "$(readlink -f "${BASH_SOURCE[0]}")" )" &> /dev/null && pwd )"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
COMPOSE_FILE="$PROJECT_ROOT/dist/compose/docker-compose.yml"

if [ ! -f "$COMPOSE_FILE" ]; then
    echo "Error: docker-compose.yml not found at $COMPOSE_FILE"
    exit 1
fi

# Using exec allows interactive commands like 'channels login'
docker compose -f "$COMPOSE_FILE" exec gateway openclaw "$@"
