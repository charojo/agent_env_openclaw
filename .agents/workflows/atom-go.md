---
description: Workflow for Antigravity to process marketing-orchestration tasks.
---

// turbo-all

## Context

**Project layout:**
- Marketing system: `upstream/openclaw_data/workspace-main/headwave-marketing/`
- Antigravity tasks: `upstream/openclaw_data/workspace-main/tasks/antigravity-backlog.md`
- Agents system: `upstream/openclaw_data/workspace-main/agents/`
- Smart router plugin: `upstream/openclaw_data/workspace-main/plugins/smart-router/`
- Cron orchestrator: `upstream/openclaw_data/workspace-main/headwave-marketing/cron/`
- Scripts: `upstream/openclaw_data/workspace-main/headwave-marketing/scripts/`

**Status convention:** `✅ Done | 🔲 Pending | ⏸️ Paused | 👀 BU Review | 💎 Human Review`

**Key backlogs (check for Antigravity-assigned work):**
- `headwave-marketing/backlog.md` — Main marketing backlog (1300+ lines)
- `tasks/antigravity-backlog.md` — Antigravity-specific tasks
- `head-office/backlog-P0.md` — Cross-team P0 items
- `BLOCKS.md` — Active system blockers

**Monitoring Tools:**
- `headwave-marketing/REPLIES.md` — Aggregated customer feedback from the JWT portal
- `headwave-marketing/pending-review/*/replies.jsonl` — Per-customer feedback details
- `headwave-marketing/feedback.md` — Legacy feedback log

**Customers file:** `headwave-marketing/CUSTOMERS.md`

---

1. **Check Feedback and Backlogs**:
    - **First Step:** Review `headwave-marketing/REPLIES.md` for recent customer messages.
    - Scan backlogs listed above for 🔲 items assigned to `antigravity`.
    - Prioritize: Feedback Responses → P0 → P1 → P2 → fundraising cards (CC-XXX).
    - **Crucial:** Identify the specific **Acceptance Criteria** for the task.
    - Read `headwave-marketing/DESIGN.md` for architecture context.
    - Check `BLOCKS.md` for items that may be unblocked by completed work.

2. **Planning**:
    - Use @[/architecture-ade] for any architectural changes.
    - Use @[/design-planning-ade] for general design and planning.
    - Create an `implementation_plan.md` that addresses each item in the **Acceptance Criteria**.
    - Get user approval.

3. **Implementation**:
    - Implement the task as specified in the plan.
    - Ensure all code is clean, documented, and follows project standards.
    - Use `type: "module"` (ESM) for new scripts — the project uses ESM imports.
    - CJS files (`.cjs`) use `require()` — respect existing format.
    - Test framework: `vitest` (config at `headwave-marketing/vitest.config.ts`).

4. **Testing and Validation**:
    - Verify the implementation with automated tests (unit/e2e).
    - **Acceptance Validation:** Manually verify each item in the **Acceptance Criteria** section of the backlog is fully met.
    - Perform manual verification if needed.

5. **Finalize and Document**:
    - **Feedback**: If responding to a request, update `REPLIES.md` or customer-specific logs.
    - **Notifications**: Ensure `REPLY-008` (Discord) is functional for any new feedback systems.
    - **Backlog**: Mark heading with ✅, add `**Completed:**` date and `**Assignee:** antigravity` lines.
    - **Design Specs**: Update `DESIGN.md`.
    - **BLOCKS**: If work resolves a blocker, move to Resolved section.
    - **Documentation**: Update any other relevant docs to stay in sync.
    - **Commit**: Use @[/commit_ade] to commit changes.