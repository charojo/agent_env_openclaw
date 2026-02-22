# Design: Resolving NPM Deprecation Warnings (INFRA-1008)

## Overview

When running `./dist/scripts/run.sh`, several NPM deprecation warnings are observed. These warnings originate from transitive dependencies of core packages (like `google-auth-library`) and tools installed during setup (like `@steipete/summarize`).

### Warnings to Fix

| Package | Version | Recommendation from NPM | Source |
| :--- | :--- | :--- | :--- |
| `glob` | `10.5.0` | Update to v11+ | `rimraf` 5.x |
| `node-domexception` | `1.0.0` | Use native `DOMException` | `fetch-blob` 3.x |
| `whatwg-encoding` | `3.1.1` | Use `@exodus/bytes` | `html-encoding-sniffer` (older versions) |

## Root Cause Analysis

Investigation using `pnpm why` reveals that these packages are pulled in by:
- **`glob@10.5.0`**: Pulled by `rimraf@5.0.10` <- `gaxios@7.1.3` <- `google-auth-library@10.5.0`.
- **`node-domexception@1.0.0`**: Pulled by `fetch-blob@3.2.0` <- `node-fetch@3.3.2` <- `gaxios@7.1.3`.
- **`whatwg-encoding@3.1.1`**: Typically pulled by older versions of `jsdom` or `html-encoding-sniffer`.

## Proposed Solution

We will use `pnpm overrides` in the root `package.json` to force these dependencies to their modern, non-deprecated versions or replacements.

### Overrides Strategy

1. **`glob`**: Override to `^11.0.1`.
2. **`node-domexception`**: This package is often used as a polyfill. Since we use Node 22 (as per `Dockerfile.source`), we can attempt to nullify it or override it if a compatible replacement exists. However, forcing `fetch-blob` or `node-fetch` to update is safer.
3. **`node-fetch`**: Force update to `undici` where possible, or override `fetch-blob` if necessary.

### Implementation Steps

#### [MODIFY] [package.json](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw/package.json)

Update the `pnpm.overrides` section:

```json
"pnpm": {
  "overrides": {
    "glob": "^11.0.1",
    "rimraf": "^6.0.1",
    "node-fetch": "npm:undici@^7.2.2"
  }
}
```

> [!NOTE]
> Forcing `node-fetch` to `undici` can be risky if the API usage is strictly Node-fetch and not Fetch-standard. An alternative is to specifically override the problematic sub-dependencies.

## Verification Plan

1. Run `pnpm install` in `upstream/openclaw`.
2. Run `./dist/scripts/run.sh` and verify warnings are gone.
3. Verify that `summarize` and `sync-feeds.ts` still function correctly.
