---
description: Workflow for Antigravity to process marketing-orchestration tasks.
---

// turbo-all

1. **Check Backlog and Design**:
    - Read `upstream/openclaw_data/workspace-coder/marketing-orchestration/backlog.md` to identify the next high-priority task.
    - **Crucial:** Identify the specific **Acceptance Criteria** for the task.
    - Read `upstream/openclaw_data/workspace-coder/marketing-orchestration/DESIGN.md` for context.

2. **Planning**:
    - Use @[/architecture-ade] for any architectural changes.
    - Use @[/design-planning-ade] for general design and planning.
    - Create an `implementation_plan.md` that addresses each item in the **Acceptance Criteria**.
    - Get user approval.

3. **Implementation**:
    - Implement the task as specified in the plan.
    - Ensure all code is clean, documented, and follows project standards.

4. **Testing and Validation**:
    - Verify the implementation with automated tests (unit/e2e).
    - **Acceptance Validation:** Manually verify each item in the **Acceptance Criteria** section of the backlog is fully met.
    - Perform manual verification if needed.

5. **Finalize and Document**:
    - **Backlog**: Mark all **Acceptance Criteria** as checked `[x]` and the task as complete in `backlog.md`.
    - **Design Specs**: Update `DESIGN.md`. Convert any implementation snippets into proper file references. Ensure the architecture sections reflect the new state.
    - **Documentation**: Update any other relevant docs (e.g., `README.md`, `sources.md`) to ensure they stay in sync with the implementation.
    - **Commit**: Use @[/commit_ade] to commit changes.
