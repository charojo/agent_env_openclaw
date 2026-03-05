#!/bin/bash
# Root entry point for the marketing research workflow
# This script wraps the workflow-engine.ts in the marketing workspace.

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
MARKETING_DIR="$PROJECT_ROOT/upstream/openclaw_data/workspace-main/marketing"

if [ ! -d "$MARKETING_DIR" ]; then
    echo "Error: Marketing directory not found at $MARKETING_DIR"
    exit 1
fi

# We need to run from the marketing directory so that relative imports
# within the TS scripts (like ./customer-loader.js) resolve correctly.
cd "$MARKETING_DIR"

# Check if npx/tsx is available
if ! command -v npx &> /dev/null; then
    echo "Error: npx not found. Please install Node.js."
    exit 1
fi

npx tsx scripts/workflow-engine.ts research "$@"
