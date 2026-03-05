#!/bin/bash
## @DOC Provide access to the blogwatcher CLI running inside the compose-gateway-1 container
# Usage: ./dist/scripts/blogwatcher.sh <command> <args>

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
COMPOSE_FILE="$PROJECT_ROOT/dist/compose/docker-compose.yml"

if [ ! -f "$COMPOSE_FILE" ]; then
    echo "Error: docker-compose.yml not found at $COMPOSE_FILE"
    exit 1
fi

docker compose -f "$COMPOSE_FILE" exec gateway blogwatcher "$@"
