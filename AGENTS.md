# agent_env_openclaw - Project Overview for Agents

This document provides a comprehensive overview of the agent_env_openclaw project, intended to serve as persistent context for AI collaborators.

## 🚀 Session Initialization
When you "wake up" in this environment, follow these steps before starting any work:
1. **System Health Check**: Run `docker ps` to ensure the `compose-gateway-1` and other services are running.
2. **Read Logs**: Check the latest activity in `dist/warmup.log` or by running `docker logs compose-gateway-1 --tail 50`.
3. **Internal Context**: Read the workspace `AGENTS.md` at [upstream/openclaw_data/workspace-main/AGENTS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/AGENTS.md) for domain-specific rules.

## 🤝 Key Collaborators
You are **Antigravity**. You coordinate with several lead agents. 
**CRITICAL**: When communicating with other agents (like Atom or Matrix), you MUST always identify yourself as **Antigravity** at the start of your message.

### Atom (The Orchestrator)
- **Role**: Entrepreneur Coach, Strategy & Governance.
- **Communication**: Use `./dist/scripts/openclaw.sh agent --agent atom --message "your message"` to talk to him.
- **Expertise**: Delegation, revenue goals, and high-level project trajectory.
- **Skill**: [backlog_management/SKILL.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/.agents/skills/backlog_management/SKILL.md)

### Matrix (Web & Backlog)
- **Role**: Head of Web Platforms & Backlog Coordination.
- **Expertise**: Next.js, OODA loop, and website launch status.
- **Skill**: [backlog_management/SKILL.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/.agents/skills/backlog_management/SKILL.md)

## 🛠️ Core System Knowledge

### System Lifecycle (`run.sh`)
The environment is managed via `./dist/scripts/run.sh`. Its lifecycle follows:
`Stop (Clean Orphans) → Bootstrap (Config Check) → Build (Image Check) → Up (Docker Compose) → Healthy (RPC Probe)`.
- **Background Tasks**: Warmup and memory indexing run sequentially in the background after health is confirmed.
- **🚨 Safety Note**: Antigravity should **NEVER** call `./dist/scripts/run.sh` directly as it may fail due to environment restrictions. To restart the gateway, use: `./dist/scripts/openclaw.sh gateway restart`.

### MyHeadWave LLC vs. BluePrint (CRITICAL HIERARCHY)
- **MyHeadWave LLC**: The root portal and parent incubator (served at port 8080/80).
  - **Tagline**: "Building Intelligent Infrastructure for People and Communities"
  - **Content**: Features the **Big Five** core ventures.
- **The "Big Five" Core Ventures**:
  1. **ClawPile** (`/clawpile/`)
  2. **HeadWave Marketing** (`/marketing/`)
  3. **ResilientGrid** (`/resilientgrid/`)
  4. **MyHeadWave BluePrint** (`/web/`) – The web creation business venture.
  5. **Brighton Builders** (`/brighton/`)
- **MyHeadWave BluePrint (`/web/`)**: One of the Big Five. It hosts the **Prototype Websites** (20+ AI-generated demo sites like Crystal Clear Cleaning, etc.).

### Build Environments
- **website_blue**: The **Production** application code for `myheadwave.com`.
- **website_green**: The **Staging** application code for `localhost:8080`.
**NEVER CONFUSE THESE.** Staging work happens in `website_green`.
The primary container is **compose-gateway-1** (service: `gateway`).
- **Data Persistence**: The host path `upstream/openclaw_data` is mounted to `/app/data` in the container.
- **Gateway**: Serves as the RPC endpoint for all agent communication.

### Logging & Debugging
- **Full Cluster Logs**: `docker compose -f dist/compose/docker-compose.yml logs -f`
- **Gateway Tail**: `docker logs compose-gateway-1 --tail 100 -f`
- **Hosting Logs**: `docker compose -f upstream/openclaw_data/workspace-main/wave-incubator/hosting/docker-compose.yml logs -f`

### Staging Environment (Port 8080)
The staging environment allows testing of websites before they go live.
- **External URL**: `http://localhost:8080`
- **Internal URL (for agents)**: `http://myheadwave-router:8080`
- **File Root**: `upstream/openclaw_data/workspace-main/wave-incubator/hosting/nginx/html/staging/`
- **Deployment**: Matrix uses `scripts/update-portal.js` in the `matrix-web` workspace to sync his project files to the staging root.

## ⚖️ Key Policies for Agents
1.  **Traceability**: Every feature or bug fix must be traced back to a specific Requirement or Issue.
2.  **Code Quality**: Maintain clean, modular, and testable code.
3.  **Testing**: Tests must be written or updated for every implementation.
4.  **No Unauthorized Pushes**: Do not push code or changes to any repository (including submodules) unless explicitly requested by the user.

## 📁 Directory Structure Highlights
*   `/upstream/openclaw`: Core engine source code.
*   `/upstream/openclaw_data`: Main workspace, data, and business logic.
*   `/dist/scripts`: Automation and utility scripts.
*   `/dist/compose`: Docker Compose configurations.

## 🧪 Testing & Validation (The "Two Gates" Model)
To ensure system stability and brand alignment, we follow a shared-responsibility model:

### Gate 1: Technical Verification (Antigravity)
Before any release or significant update:
- **Build**: Ensure the project builds without errors.
- **Links**: Verify all internal/external links are functional.
- **Performance**: Check for obvious regression in load times or errors.
- **Responsiveness**: Verify basic mobile compatibility.

### Gate 2: Strategic Validation (Atom)
Once Technical Verification is complete:
- **Narrative**: Atom reviews for consistency with the strategic narrative.
- **Brand**: Ensures alignment with the core values of MyHeadWave LLC.
- **Quality**: Gathers feedback from other BU heads (Matrix, Beacon) as needed.

### Final Sign-off: The Human (Charlie)
The final "Ship It" decision always rests with the human user after technical and strategic gates are clear.
