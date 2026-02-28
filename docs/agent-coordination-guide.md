# OpenClaw Multi-Agent Coordination Guide

This guide outlines best practices for coordinating multiple agents within the OpenClaw ecosystem, based on the **Axon** orchestration patterns and industry standards.

---

## 1. Architectural Overview: Manager-Worker Pattern

The most effective way to coordinate agents in OpenClaw is through a hierarchical **Parent-Subagent** relationship.

- **Manager Agent (Axon)**: Handles high-level strategy, breaks down complex objectives into subtasks, and assigns them to worker agents.
- **Worker Agents (Atom)**: Specialized agents focused on specific tasks (e.g., search, content generation, coding).

### Benefits:
- **State Isolation**: Each agent has its own context window and memory.
- **Parallelism**: Multiple workers can perform searches or data processing simultaneously.
- **Quality Control**: The parent reviews worker output before final delivery.

---

## 2. Communication Patterns

### Native OpenClaw `sessions_*` Tools
OpenClaw provides built-in tools for programmatic agent coordination:
- `sessions_spawn`: Programmatically create a new agent session with a specific profile and instructions.
- `sessions_send`: Send messages or instructions to an existing session.
- `sessions_list`: Monitor active agent sessions.
- `sessions_history`: Retrieve the context/history of a sub-agent for review.

### Shared State & JSONL Streams
For robust, multi-agent persistence, use the **JSONL Event Stream** pattern:
- **Location**: `memory/agent-handoffs/` or a workspace-specific directory.
- **Implementation**: Agents use a tool like `submit_event` to append structured JSON lines.
- **Why?**: JSONL is robust against container restarts and allows multiple agents to append data without file locking issues.

```json
{
  "timestamp": "2026-02-25T...",
  "type": "TASK_RESULT",
  "source": "worker-alpha",
  "content": { "summary": "Found 3 leads", "output_path": "/data/leads.csv" }
}
```

### Deterministic Orchestration
Avoid relying purely on "agent vibes" for complex workflows. Use a deterministic layer:
- **Boards & Transitions**: Define the states an agent can be in (e.g., `RESEARCH`, `REVIEW`, `PUBLISH`).
- **Standard Hand-offs**: Use predefined file locations ([./handoff.md](./handoff.md)) for passing data between agents.

---

## 3. Strategic Agent Design

### Model Optimization
Pick the right model for the right "rank":
- **Strategic Layer**: Use high-reasoning models (Claude 3.5 Sonnet, MiniMax-M2.5) for the Manager agent.
- **Execution Layer**: Use faster, cheaper models (Llama 3 8B, GPT-4o-mini) for repetitive worker tasks.

### Role Specialization
Define clear boundaries for each agent profile to minimize redundant token usage:
- **Scout**: Search-only, returns URLs.
- **Writer**: Processes URLs into text.
- **Fact-Checker**: Validates Writer's output against Scout's URLs.

---

## 4. Resilience & Reliability

### Fallback Chains
Always define a fallback model for critical agents:
1. **Primary**: High-performing API (e.g., Claude).
2. **Secondary**: Robust API fallback (e.g., GPT-4).
3. **Local**: `node-llama-cpp` for offline availability.

### Multi-Agent Consensus
For destructive or high-risk actions (e.g., deleting a database, deploying to production):
- Require a "Triple-Check": Two independent agents must approve the action before the Manager executes it.

### Observability
Use OpenClaw's **Mission Control** to monitor coordination:
- Keep the `gateway.log` accessible to all agents.
- Log tool execution times to identify bottlenecks in the coordination chain.

---

## 5. Implementation Checklist
- [ ] Define the Manager and Worker profiles.
- [ ] Setup the `sessions_*` tools in the Manager's config.
- [ ] Initialize the shared workspace directory.
- [ ] Implement the JSONL event logger tool.
- [ ] Verify the fallback chain with a connectivity test.

---
**End of Guide**
