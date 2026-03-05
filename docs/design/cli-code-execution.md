# Design: CLI Agent Code Execution

## Overview
The goal is to enable OpenCLAW agents (specifically those interacting via the CLI) to **write** and **execute** software.
This capability allows the agent to verify its own code, perform data analysis, or automate local tasks.

## Architecture

### 1. New Tool: `PythonExecutionTool`
We will introduce a new tool `python_exec` (or `sandbox_exec`) that allows the agent to run Python code.

**Schema:**
```typescript
type PythonExecSchema = {
  code: string; // The python code to execute
  requirements?: string[]; // Optional pip requirements
  timeoutMs?: number;
}
```

### 2. Execution Environment
To ensure safety and consistency, code should be executed in an isolated environment.
There are two main approaches:

#### A. Docker-based Execution (Recommended)
- The Gateway spawns a *new* Docker container (e.g., `python:3.11-slim`) for each execution or keeps a warm pool.
- **Pros**: High isolation, prevents damaging the host/gateway container.
- **Cons**: Requires Gateway to have access to Docker socket (which it seemingly already has).

#### B. Local Process Execution (Simpler, Less Safe)
- Execute `python3 -c <code>` directly in the Gateway container.
- **Pros**: Trivial implementation.
- **Cons**: Agent can access Gateway internals, environment variables, etc. Only suitable for trusted agents/local dev.

### 3. CLI Integration
The user interacts via `dist/scripts/openclaw.sh agent ...`.
The `vllm-agent` (or any agent) needs to have this tool enabled in its config (`openclaw.json` or agent-specific config).

## Proposed Implementation Steps

1.  **Create Tool**: Implement `createPythonExecTool` in `src/agents/tools/python-exec-tool.ts`.
2.  **Register Tool**: Add to `createOpenClawTools` in `openclaw-tools.ts`.
3.  **Docker Bridge**: Utilization of `docker.ts` (seen in sandbox dir) to spawn ephemeral containers.
4.  **Configuration**: Add a flag `allowCodeExecution: true` to the agent config to enable this tool.

## Example Usage

**User Prompt:**
```bash
./dist/scripts/openclaw.sh agent --agent vllm-agent --message "Write a script to calculate the first 100 fibonacci numbers and verify the 100th one."
```

**Agent Action:**
1.  **Call Tool**: `python_exec({ code: "def fib... print(fib(100))" })`
2.  **Receive Result**: `354224848179261915075`
3.  **Final Response**: "I calculated the 100th Fibonacci number: 354224848179261915075."

## Security Considerations
- **Sandboxing**: Docker is critical.
- **Timeouts**: Hard limits on execution time.
- **Network**: Disable network access for the sandbox container unless explicitly required.
