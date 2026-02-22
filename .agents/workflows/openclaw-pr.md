---
description: Standardized workflow for preparing and submitting high-quality OpenClaw PRs
---

# OpenClaw PR Preparation Workflow

Use this workflow to ensure your PR adheres to OpenClaw's strict contribution etiquette and technical standards.

## 1. Environment Alignment
// turbo
1. Verify the Node.js engine requirement in `package.json`.
2. Align local runtime:
   ```bash
   nvm use 22 || nvm install 22
   ```
3. Enable corepack for `pnpm` stability:
   ```bash
   corepack enable
   ```

## 2. Pre-Commit Verification
1. Run the project's quality suite:
   ```bash
   pnpm check
   ```
2. **Specialized Testing**: Always use the correct Vitest configuration for the file type:
   - **Unit Tests**: `pnpm vitest run -c vitest.unit.config.ts path/to/file`
   - **E2E Tests**: `pnpm vitest run -c vitest.e2e.config.ts path/to/file`
   - **Gateway Tests**: `pnpm vitest run -c vitest.gateway.config.ts path/to/file`
3. If working on tests, ensure cross-platform path compatibility using `normalizePath`.

## 3. Handling Failures & Maintenance
If `pnpm check` or tests fail, or you encounter a messy git state:
1. **Analyze Errors**: Check for common regressions like `TS2349` (calling a `never` type).
   - **The Why**: This usually happens when a variable is initialized as `null` and assigned inside an async closure. TypeScript's control flow analysis may incorrectly narrow the variable at the call site.
   - *Fix*: Align with upstream's preferred pattern: Use a **Type Guard** (`typeof x === 'function'`) followed by a **Type Assertion** (`(x as Function)()`) at the call site.
2. **Sync Workflow (Preferred)**: If your branch is stale or conflicts during rebase are overwhelming:
   ```bash
   git stash
   git fetch origin main
   git checkout fix-branch && git reset --hard origin/main
   git stash pop
   # Resolve local conflicts, then:
   pnpm check && git push origin fix-branch -f
   ```
3. **Avoid Ad-hoc `tsc`**: Do NOT run `pnpm tsc path/to/file.ts`. This bypasses the project's `tsconfig.json` and will report thousands of false errors. Always use `pnpm check` or `pnpm tsgo` for reliable verification.
4. **Clean State Recovery**: If git becomes "noisy" or stalled during a merge/rebase:
   ```bash
   git merge --abort || git rebase --abort || git cherry-pick --abort
   git reset --hard HEAD
   ```

## 4. Submodule Context
> [!NOTE]
> When working in `upstream/openclaw`, ensure your terminal `cwd` is the submodule root for all `pnpm` and `scripts/` commands.

## 5. Atomic Commits
// turbo
1. Use the internal committer script for all changes to ensure staging isolation and proper formatting:
   ```bash
   ./scripts/committer "type(scope): concise description" path/to/file1 path/to/file2
   ```
   > [!IMPORTANT]
   > Do NOT use `git commit -a` or `git add .` as these often include collateral formatting churn.

## 6. PR Submission
1. Review `.github/pull_request_template.md`.
2. Ensure the following sections are explicitly filled in the PR body:
   - **Security Impact**: Mandatory `Yes/No` for all sub-items.
   - **Human Verification**: Describe exactly what *you* tested, not just CI.
   - **Evidence**: Link to session logs or attach screenshots.
3. Check the **AI-assisted** box if you used an agent like Antigravity.

## 5. Post-Submission
1. Monitor Greptile for automated feedback.
2. If Greptile is stuck on an outdated commit, trigger a rerun:
   ```bash
   git commit --allow-empty -m "chore: rerun greptile" && git push
   ```
