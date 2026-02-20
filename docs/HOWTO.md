# HOWTO: Managing the OpenClaw Distribution

This guide explains how to use the automation scripts provided in this repository to manage your OpenClaw distribution.

## Prerequisites

- **Docker**: Required for building and running the OpenClaw gateway.
- **Git**: Required for submodule management.

## Scripts Overview

All management scripts are located in `dist/scripts/`.

### 1. Bootstrap (`dist/scripts/bootstrap.sh`)
**Purpose**: Initializes the environment for the first time or after a clean clone.
- **What it does**:
  - Initializes and updates git submodules (`upstream/openclaw`).
  - Checks for required dependencies (Docker, Docker Compose).
  - Creates a default `.env` file if it doesn't exist.
  - Creates a default `dist/configs/gateway.env` if it doesn't exist.
- **When to use**: Run this first after cloning the repo, or whenever you want to ensure submodules are up to date.

### 2. Build (`dist/scripts/build.sh`)
**Purpose**: Build the OpenClaw distribution image and run initial setup.
- **What it does**:
  - Triggers a `docker compose build` using the official OpenClaw installation script.
  - Automatically launches the **interactive onboarding wizard** (`openclaw onboard`) after a successful build.
- **When to use**: Run this to initialize your OpenClaw image or whenever you want to re-run the onboarding process.

### 3. Run (`dist/scripts/run.sh`)
**Purpose**: Launches the OpenClaw distribution.
- **What it does**:
  - Automatically runs `bootstrap.sh` if the `.env` file is missing.
  - Starts the gateway service in detached mode using `docker-compose up -d`.
- **When to use**: Run this to start your personal AI assistant.

---

## Standard Workflow

1.  **Initial Setup**:
    ```bash
    ./dist/scripts/bootstrap.sh
    ```

3.  **Persistence**:
    The distribution creates an `openclaw_data/` directory in the project root. This directory is mounted into the container at `/app/data` to ensure your logs, memory, and settings survive container restarts.
    - `OPENCLAW_DATA_DIR`: Defaults to `/app/data`.
    - `OPENCLAW_CONFIG_PATH`: Defaults to `/app/data/openclaw.json`.

3.  **Build and Onboard**:
    ```bash
    ./dist/scripts/build.sh
    ```
    This script will build the base image and then immediately drop you into the **interactive onboarding wizard**. Follow the prompts to configure your AI assistant.
    > [!TIP]
    > **BuildKit and Buildx**
    >
    > Modern Docker builds use **BuildKit**, which is faster and more efficient than the legacy builder. **Buildx** is the CLI plugin that enables these features.
    >
    > The build script automatically detects if `buildx` is missing and falls back to the legacy builder. However, if you still encounter errors:
    >
    > 1.  **Install Buildx**:
    >     - **Linux**: `sudo apt-get update && sudo apt-get install docker-buildx-plugin`
    >     - **macOS/Windows**: Included in Docker Desktop. Ensure it's enabled in settings.
    > 2.  **Manual Fallback**: If you cannot install Buildx, try running with BuildKit disabled by placing the environment variable **before** the command:
    >     `DOCKER_BUILDKIT=0 ./dist/scripts/build.sh`

## Troubleshooting Common Docker Issues

### 1. "docker-credential-desktop.exe: executable file not found"
This usually happens if you are using **WSL2** and your Linux Docker configuration is "contaminated" with Windows settings.
- **Fix**: Open `~/.docker/config.json` and remove the line `"credsStore": "desktop.exe"`.
- **Why**: Docker is trying to use a Windows-only credential manager on Linux.

### 2. "fork/exec ... buildx: no such file or directory"
This happens if you have a broken `buildx` registration or a missing plugin.
- **Fix**: The `build.sh` script handles this by falling back to the legacy builder automatically. If it still fails, follow the **BuildKit and Buildx** tip above.

### 3. Permission Denied
If you get `Permission denied` when running Docker commands:
- **Fix**: Add your user to the docker group: `sudo usermod -aG docker $USER`.
- **Note**: You must log out and back in for this to take effect.

4.  **Start Services**:
    ```bash
    ./dist/scripts/run.sh
    ```

5.  **View Logs**:
    ```bash
    # The scripts handle version detection, but for manual commands:
    docker compose -f dist/compose/docker-compose.yml logs -f
    ```

6.  **Shutdown**:
    ```bash
    docker compose -f dist/compose/docker-compose.yml down
    ```
