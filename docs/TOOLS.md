# OpenClaw Distribution - Required Tools

The following shell utilities and runtimes are required for the OpenClaw distribution to function correctly, particularly for marketing orchestration and coordination tasks.

## Container Utilities (Installed via Dockerfile)

| Tool | Purpose |
| :--- | :--- |
| `jq` | JSON processing for API responses and configuration audits. |
| `curl` | Fetching external resources and triggering webhooks. |
| `git` | Managing upstream updates and version tracking. |
| `ffmpeg` | Required for media processing in certain extensions (imessage, voice). |
| `procps` | Process management utilities (`ps`, `top`). |

## Runtimes

| Runtime | Version | Scope |
| :--- | :--- | :--- |
| **Node.js** | `>=22.12.0` | Core gateway execution and TypeScript coordination. |
| **Go** | `1.24.0` | Native tool execution (e.g., `blogwatcher`). |
| **Python 3** | Latest | Support scripts and certain LLM utilities. |

## Managed Tools (Installed via script)

- **blogwatcher**: News/RSS scanning tool (Go).
- **summarize**: LLM-based text summarization CLI (Node).
