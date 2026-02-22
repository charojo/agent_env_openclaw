# Minimax Authentication Guide

This distribution uses a "split-auth" strategy for Minimax to ensure maximum reliability and compatibility.

## 1. Standard Agents (Main, Writer)
These agents use the **Minimax API Key** (`sk-api-...`) authenticated via a standard Anthropic-compatible header.

- **Provider**: `minimax`
- **Auth Mode**: `api_key`
- **Endpoint**: `https://api.minimax.io/anthropic`
- **Environment Key**: `MINIMAX_API_KEY` (in `dist/configs/gateway.env`)

## 2. Coding Agent (Coder)
The coding agent uses the **Minimax Coding Plan** authenticated via **OAuth**. This is the only reliable way to utilize Coding Plan features in OpenClaw.

- **Provider**: `minimax-portal`
- **Auth Mode**: `oauth`
- **Endpoint**: `https://api.minimax.io/anthropic` (Global)

### Initial Setup
To authorize the Coding Agent, run the following command and follow the browser instructions:

```bash
docker exec -it compose-gateway-1 openclaw models auth login --profile minimax-portal:default
```

## Troubleshooting
- If the Coder agent fails with `401 Unauthorized`, re-run the OAuth login command.
- If the Main agent fails, verify the `MINIMAX_API_KEY` is correct in `gateway.env` and restart the gateway.
