# Design Document: vLLM Integration in Docker Compose

## Overview
This document describes the architectural changes made to internalize the vLLM model provider within the OpenClaw Docker Compose environment. Previously, OpenClaw relied on a native vLLM instance running on the host machine. This integration makes the deployment self-contained and simplifies environment setup.

## Current Architecture
The OpenClaw Gateway runs in a Docker container, while vLLM was expected to run on the host. This required complex networking (using bridge IPs) and manual startup of multiple components.

## Proposed Architecture
We are adding a dedicated `vllm` service to the `docker-compose.yml` file.

figure 1: diagram

![figure 1: diagram](../assets/diagrams/vllm-integration_1_diagram.svg)

<details>
<summary>Mermaid Source</summary>

```mermaid
graph TD
    Client["Web Browser / Control UI"] -->|Port 18789| GW["OpenClaw Gateway (Docker)"]
    GW -->|Internal Port 8000| VLLM["vLLM OpenAI Server (Docker)"]
    VLLM -->|CUDA/NVIDIA| GPU["Host NVIDIA GPU"]
    VLLM -->|Bind Mount| HF_CACHE["~/.cache/huggingface"]
```

</details>
### Key Components

#### 1. vLLM Service
- **Image**: `vllm/vllm-openai:latest`
- **GPU Support**: Utilizes `nvidia-container-toolkit` for hardware acceleration.
- **Model**: `meta-llama/Meta-Llama-3-8B-Instruct`
- **Resource Management**: 
  - `gpu-memory-utilization`: Adjusted to `0.8` to ensure it fits within 8GB VRAM (RTX 4070).
- **Authentication**: Uses `HF_TOKEN` for gated model access.

#### 2. OpenClaw Gateway
- **Hostname Resolution**: Uses the internal Docker network hostname `vllm` instead of `127.0.0.1` or `172.18.0.1`.
- **Dependency**: Explicitly depends on the `vllm` service.

## Security Considerations
- **Internal Communication**: Port 8000 for vLLM is exposed to the local bridge only.
- **Host Exposure**: Port 18789 is bound to `127.0.0.1` on the host to prevent external access.

## Migration Paths
- Existing users with native vLLM setups can continue using them by updating `openclaw.json` to point back to the host IP, but the Docker-native approach is now the recommended path for the distribution.
