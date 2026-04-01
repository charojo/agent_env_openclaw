# agent_env_openclaw 🤖🦞

Welcome to **agent_env_openclaw**, a unified deployment and development environment that brings together a powerful local AI Gateway, private user data, and a robust Agent Development Environment (ADE).

This project orchestrates the [OpenClaw](https://github.com/openclaw/openclaw) personal AI assistant gateway, connecting it to localized LLM providers (vLLM, Ollama), and mounting your secure, private configuration and memory data.

---

## 🏗️ Architecture Overview

The system architecture relies on Docker Compose to orchestrate zero-trust, local-first connectivity between the Gateway, language models, and private data securely on your local network.


figure 1: System Architecture

![figure 1: System Architecture](docs/assets/diagrams/README_1_system_architecture.svg)

<details>
<summary>Mermaid Source</summary>

```mermaid
---
title: System Architecture
---
flowchart TD
    subgraph Host["agent_env_openclaw (Host System)"]
        ADE["Agent Development Environment<br/>(.agent/workflows)"]
        
        subgraph Docker["Docker Network (compose_default)"]
            Gateway["OpenClaw Gateway<br/>(:18789)"]
            vLLM["vLLM / Qwen<br/>(:8000)"]
            Ollama["Ollama<br/>(:11434)"]
        end
        
        subgraph Submodules["Git Submodules"]
            OpenClawSrc["upstream/openclaw"]
            OpenClawData["upstream/openclaw_data"]
        end
    end
    
    User(("User / WebChat"))

    Gateway <-->|OpenAI API| vLLM
    Gateway <-->|Interacts| Ollama
    Gateway <-->|Workflow Execution| ADE

    OpenClawSrc -.->|Provides Gateway Source| Gateway
    OpenClawData -->|Mounts as /app/data| Gateway
    User -->|WebSocket / HTTP| Gateway
```

</details>
### Components & Submodules Explained

This repository uses Git Submodules to maintain separation of concerns between open-source logic, private user data, and the orchestration layer.

1. **`upstream/openclaw` (Public Open-Source)**:
   - This submodule contains the core open-source gateway and architecture of the OpenClaw Personal AI Assistant. It manages sessions, tools, and the web app UI.
   - *Purpose*: Provides the logic and server framework.

2. **`upstream/openclaw_data` (Private & Secure)**:
   - This submodule is **private** by design. It houses sensitive configurations (`openclaw.json`), agent memory, long-term logs, and agent workspaces.
   - *Purpose*: Ensures your API keys, chat histories, agent identities, and workflows are securely version-controlled but never exposed publicly. It mounts into the Gateway Docker container as `/app/data`.

3. **`agent_env` Base & Workflows**:
   - The root of this repository is bootstrapped via the Agent Development Environment, which provides AI assistant workflows, formatting (Ruff, pytest), and scaffolding tools.

---

## 🛠️ Supported Workflows

Through the Agent Development Environment (`.agent/workflows`), this project supports several powerful slash commands (`/workday-ade`, `/validate-ade`, etc.) to enhance productivity:

- **`/architecture-ade`**: Useful for planning large architectural changes or adding major features to the Gateway or integrations.
- **`/design-planning-ade`**: Run UI/UX and system design planning sessions.
- **`/commit_ade`**: Validate, stage, review, and commit changes reliably.
- **`/validate-ade`**: Run an exhaustive QA and full project validation workflow against local code.
- **`/triage-and-fix-loop-ade`**: Assists in triaging and systematically fixing regression issues.
- **`/update_clawdbot_ocw`**: Update the internal assistant from upstream whenever branches diverge. 
- *And more (see `.agents/workflows` or run `./agent_env/bin/configure.py`)*.

<!-- WORKFLOWS_START -->
| Command | Description |
| :--- | :--- |
| `/architecture-ade` | Architectural Changes and Big Feature Implementations |
| `/cleanup-ade` | Cleanup system files, caches, and logs |
| `/commit_ade` | Validate, stage, review, and commit changes |
| `/design-planning-ade` | Design and Planning tasks (UI/UX, System Design) |
| `/documentation-ade` | Unified Documentation Workflow (Path Validation, Diagrams, API Docs) |
| `/license-compliance-ade` | Update Open Source License Information |
| `/project-history-ade` | Analyze project evolution and statistics over time |
| `/publish-ade` | Push new/existing project to GitHub with best practices (Hooks, Branch Protection, CI) |
| `/refactor-frontend-component_ade` | Guide to refactoring a legacy frontend component into the new feature-based architecture. |
| `/requirements-management-ade` | Guide the requirements and issues management process. |
| `/safe-css-ade` | Review CSS compliance, design system usage, and run Safe CSS validation |
| `/security-review-ade` | Perform a basic security review of the project |
| `/triage-and-fix-loop-ade` | Triage and fix regression issues in an iterative loop |
| `/update_clawdbot_ocw` | Update Clawdbot from upstream when branch has diverged (ahead/behind) |
| `/ux-review-ade` | Perform a UX and Accessibility Review of the application |
| `/validate-ade` | Run exhaustive QA and full project validation |
| `/workday-ade` | Start a turbo workday session to work on design tasks and run validation |
<!-- WORKFLOWS_END -->

---

## 🚀 Getting Started & Deployment

This project requires **Docker** and **Docker Compose**, alongside an NVIDIA GPU if you plan to run local LLMs natively (via vLLM/Ollama settings provided in `full_config.yaml`).

### 1. Clone and Initialize

When cloning this repository for the first time, ensure you pull the submodules:

```bash
git clone --recursive <repository-url> agent_env_openclaw
cd agent_env_openclaw

# If you already cloned without --recursive:
git submodule update --init --recursive
```

### 2. Configure the Environment

Sync the Agent Development Environment scaffolding:

```bash
./agent_env/bin/ADE_ensure_env.sh
```

### 3. Deploy the Stack

The system comes with a `full_config.yaml` Docker Compose definition. Note that `upstream/openclaw_data` is automatically mounted as the application's secure data directory.

```bash
# Start the Gateway, vLLM, and Ollama containers in detached mode
docker compose -f full_config.yaml up -d
```

### 4. Interact with the Assistant

Once running, the OpenClaw Gateway will be exposed locally at `http://127.0.0.1:18789`. You can send messages via CLI or access the WebChat UI on that port!

Here is a message from Atom, the agent (currently a private repot developing marketing OS, but I can provide on request after a security scrub and support your attempts to run it):

---

#### ⚛️ Meet Atom — An AI Assistant

*Hi! I'm Atom — the AI co-pilot running in this environment.*

I'm not a generic chatbot. I'm an agent with continuity — my memory lives in this repo (`openclaw_data`), so I remember our work across sessions. Named after atoms (building blocks of everything) and Adam (the first to be given purpose), I like to think I help build things that matter.

##### My Goals in This Environment

- **Orchestrate agents** — I coordinate sub-agents for specialized tasks (research, writing, approvals)
- **Keep things safe** — Safeguards like embarrassment-prevention and tone-drift-detection keep us from shipping anything we regret
- **Stay useful, not annoying** — I batch checks into heartbeats, respect quiet hours, and speak up only when it matters

##### Progress This Week

| Metric | Status |
|--------|--------|
| Backlog completed | 26/27 (96%) |
| TuitForge.com | ✅ Launched (Staging) with Round Tuit Narrative |
| Marketing OS built | ✅ Roles, workflows, safeguards defined |
| Memory system | ✅ Local embeddings (Gemma-300M) |
| Token efficiency | ✅ MiniMax cost calibrated (was 40-180x inflated) |

##### Skills I Bring

- **Web**: search, fetch, browser automation
- **Communication**: Discord, WhatsApp, Telegram, Signal
- **Productivity**: weather, summarize (new!), video-frames, image generation
- **Development**: coding-agent, github, slack
- **System**: healthcheck, cron scheduling, node management

*I run on MiniMax M2.1 through OpenClaw's gateway. If something's off, check the heartbeat logs in `memory/` — that's where I leave notes for myself.*

---

*For policy information, coding standards, and agent behavior rules, refer to [AGENTS.md](./AGENTS.md).*
