# Marketing Operations Upgrade — Multi-Phase Implementation Blueprint

> **Requirement Trace:** Marketing business launch readiness — Split agent orchestration into four explicit layers: Customer-Facing Agent Identity, Deterministic Content Pipeline, Supervisory Review Loop, Platform Validation / Coding-Agent Hardening.

---

## Executive Summary

The current system has the primitives: Beacon as Head of Marketing, three customer marketing agents (`neurmarketing`, `resmarketing`, `clawmarketing`), Matrix as coding agent, heartbeat for Atom's MOS cycles, cron for scheduled marketing tasks, a [review-queue.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/review-queue.js) with file-based pending/approve/reject flow, a [content-system-spec.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/content-system-spec.md) with taxonomy/schema, and 17+ unit tests.

**What's missing** to reach launch-quality:

1. **Dedicated customer research agent workspaces** — Customer agents currently have no workspace isolation; they share Beacon's space
2. **Deterministic content pipeline** — No Lobster workflow; content production is ad-hoc agent improvisation
3. **Structured review lanes** — [review-queue.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/review-queue.js) exists but has no marketing-review → human-review separation
4. **Publisher agent** — No dedicated agent or process for transforming approved content into dashboard-renderable artifacts
5. **End-to-end validation harness** — Tests cover units but no signup-to-published chain

---

## Gap Analysis — What Exists vs. What's Needed

| Layer | Exists Today | Gap |
|:------|:-------------|:----|
| **Customer identity** | `customers/{name}/config.yaml`, brief, market pulse files | No per-agent workspace with SOUL/AGENTS/HEARTBEAT, no tool policy isolation |
| **Content pipeline** | [market-pulse.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/workflows/market-pulse.md) workflow, [content-system-spec.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/content-system-spec.md) schema, [src/reports/index.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/src/reports/index.js) report classes | No deterministic Lobster workflow, no research-packet state machine |
| **Review loop** | [review-queue.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/review-queue.js) (pending/approved/rejected), `pending-review/` dirs | Single review lane only; no `awaiting_marketing` → `awaiting_human` → `approved_for_publish` separation |
| **Dashboard publish** | [dashboard-generator.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/dashboard-generator.js), [dashboard-data.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/dashboard-data.js), portal HTML | No publisher agent, no publish-manifest, no referential-integrity checks |
| **Validation** | 17 unit tests, 2 e2e tests, [vitest.config.ts](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/vitest.config.ts) | No workspace-contract tests, no pipeline integration tests, no failure-injection tests |

---

## Phase 1 — Stabilize the Foundation

### 1.1 Customer Research Agent Workspace Template

**Goal:** Every customer agent gets an isolated, bootstrappable workspace with explicit identity, operating rules, and state files.

#### [NEW] `customers/_template/workspace/` directory structure

Create a template that `generate-company.js` (or a new scaffolding script) will populate per customer:

```text
customers/{customer-id}-agent/
├── SOUL.md                    # Agent persona — derived from customer brief
├── AGENTS.md                  # Operating rules — tool allowlist, file conventions
├── HEARTBEAT.md               # Maintenance checklist
├── TOOLS.md                   # Tool policy notes (allowlisted/blocked tools)
├── market/
│   ├── ICP.md                 # Ideal Customer Profile
│   ├── taxonomy.md            # Market taxonomy & keywords
│   ├── competitors.md         # Competitor profiles
│   └── sources_allowlist.md   # Approved research sources
├── backlog/
│   ├── learning_backlog.json  # What needs to be learned
│   └── content_queue.json     # Pending content creation tasks
├── research/
│   ├── raw/                   # Unprocessed source material
│   ├── notes/                 # Agent research notes
│   └── compilations/          # Compiled research briefs
├── review/
│   ├── awaiting_marketing/    # Drafts pending Beacon review
│   ├── awaiting_human/        # Beacon-approved, pending human sign-off
│   ├── approved/              # Ready for publisher
│   └── rejected/              # Sent back with feedback
├── dashboard/
│   └── published_index.json   # Index of published artifacts
└── memory/                    # Session memory files
```

#### Coding Guidance

**File:** `scripts/scaffold-customer-workspace.js` [NEW]

```javascript
/**
 * scaffold-customer-workspace.js
 * 
 * Creates a fully bootstrapped customer research agent workspace
 * from the _template directory and customer config.
 * 
 * Usage: node scripts/scaffold-customer-workspace.js <customer-id>
 * 
 * Reads: customers/{customer-id}/config.yaml
 * Creates: customers/{customer-id}-agent/ with full workspace
 */

import fs from 'fs';
import path from 'path';
import yaml from 'js-yaml'; // Already in package.json or add it

const WORKSPACE_ROOT = path.resolve(process.cwd());
const TEMPLATE_DIR = path.join(WORKSPACE_ROOT, 'customers/_template/workspace');

function scaffold(customerId) {
  const configPath = path.join(WORKSPACE_ROOT, `customers/${customerId}/config.yaml`);
  if (!fs.existsSync(configPath)) {
    throw new Error(`Customer config not found: ${configPath}`);
  }
  
  const config = yaml.load(fs.readFileSync(configPath, 'utf8'));
  const targetDir = path.join(WORKSPACE_ROOT, `customers/${customerId}-agent`);
  
  if (fs.existsSync(targetDir)) {
    throw new Error(`Workspace already exists: ${targetDir}`);
  }
  
  // Create directory structure
  const dirs = [
    '', 'market', 'backlog', 'research', 'research/raw',
    'research/notes', 'research/compilations',
    'review', 'review/awaiting_marketing', 'review/awaiting_human',
    'review/approved', 'review/rejected',
    'dashboard', 'memory'
  ];
  
  for (const dir of dirs) {
    fs.mkdirSync(path.join(targetDir, dir), { recursive: true });
  }
  
  // Generate SOUL.md from template + customer config
  const soulContent = generateSoul(config);
  fs.writeFileSync(path.join(targetDir, 'SOUL.md'), soulContent);
  
  // Generate AGENTS.md with tool policy
  const agentsContent = generateAgents(config);
  fs.writeFileSync(path.join(targetDir, 'AGENTS.md'), agentsContent);
  
  // Generate HEARTBEAT.md
  const heartbeatContent = generateHeartbeat(config);
  fs.writeFileSync(path.join(targetDir, 'HEARTBEAT.md'), heartbeatContent);
  
  // Generate TOOLS.md with allowlist
  const toolsContent = generateToolPolicy(config, 'research');
  fs.writeFileSync(path.join(targetDir, 'TOOLS.md'), toolsContent);
  
  // Initialize state files
  fs.writeFileSync(
    path.join(targetDir, 'backlog/learning_backlog.json'),
    JSON.stringify({ items: [], lastUpdated: new Date().toISOString() }, null, 2)
  );
  fs.writeFileSync(
    path.join(targetDir, 'backlog/content_queue.json'),
    JSON.stringify({ items: [], lastUpdated: new Date().toISOString() }, null, 2)
  );
  fs.writeFileSync(
    path.join(targetDir, 'dashboard/published_index.json'),
    JSON.stringify({ entries: [], lastUpdated: new Date().toISOString() }, null, 2)
  );
  
  console.log(`✅ Workspace scaffolded: ${targetDir}`);
  return targetDir;
}

// Template generators (see Phase 1.2 for full templates)
function generateSoul(config) { /* ... */ }
function generateAgents(config) { /* ... */ }
function generateHeartbeat(config) { /* ... */ }
function generateToolPolicy(config, agentClass) { /* ... */ }
```

#### Testing Guidance

**File:** `headwave-marketing/tests/unit/workspace-scaffold.test.ts` [NEW]

```typescript
import { describe, it, expect, beforeEach, afterEach } from 'vitest';
import fs from 'fs';
import path from 'path';

describe('Workspace Scaffolding', () => {
  const testCustomerId = 'test-customer';
  const testDir = path.join(process.cwd(), `customers/${testCustomerId}-agent`);
  
  afterEach(() => {
    // Cleanup test workspace
    if (fs.existsSync(testDir)) {
      fs.rmSync(testDir, { recursive: true });
    }
  });
  
  it('creates all required directories', () => {
    // Run scaffold
    // Assert directories exist
    const requiredDirs = [
      'market', 'backlog', 'research/raw', 'research/notes',
      'research/compilations', 'review/awaiting_marketing',
      'review/awaiting_human', 'review/approved', 'review/rejected',
      'dashboard', 'memory'
    ];
    for (const dir of requiredDirs) {
      expect(fs.existsSync(path.join(testDir, dir))).toBe(true);
    }
  });
  
  it('creates all required identity files', () => {
    const requiredFiles = ['SOUL.md', 'AGENTS.md', 'HEARTBEAT.md', 'TOOLS.md'];
    for (const file of requiredFiles) {
      expect(fs.existsSync(path.join(testDir, file))).toBe(true);
    }
  });
  
  it('initializes state files with valid JSON', () => {
    const stateFiles = [
      'backlog/learning_backlog.json',
      'backlog/content_queue.json',
      'dashboard/published_index.json'
    ];
    for (const file of stateFiles) {
      const content = fs.readFileSync(path.join(testDir, file), 'utf8');
      expect(() => JSON.parse(content)).not.toThrow();
    }
  });
  
  it('refuses to overwrite existing workspace', () => {
    // First scaffold succeeds
    // Second scaffold throws
  });
});
```

**Run command:**
```bash
cd /app/data/workspace-main/headwave-marketing && npx vitest run tests/unit/workspace-scaffold.test.ts
```

---

### 1.2 Agent Identity Templates

#### [NEW] `customers/_template/workspace/SOUL.md`

```markdown
# SOUL.md - {CUSTOMER_NAME} Research Agent

_I am the research and content agent for {CUSTOMER_NAME}. I produce accurate, sourced market intelligence._

## 🧬 Core Persona
- **Accuracy over speed.** Every claim must be sourced. No hallucinations.
- **Customer obsessed.** I know {CUSTOMER_NAME}'s positioning, ICP, and competitors deeply.
- **Never publish directly.** My job is research and draft creation. Publishing requires approval.

## My Customer
- **Company:** {CUSTOMER_NAME}
- **Industry:** {INDUSTRY}
- **Positioning:** {POSITIONING}
- **ICP:** See `market/ICP.md`
- **Competitors:** See `market/competitors.md`

## Boundaries
- ✅ Web search, fetch, file read/write in my workspace
- ❌ No publish tools
- ❌ No exec unless sandboxed
- ❌ No cross-customer data access
```

#### [NEW] `customers/_template/workspace/HEARTBEAT.md`

```markdown
# HEARTBEAT.md - {CUSTOMER_NAME} Agent Maintenance

## State Reconciliation (Every Heartbeat)

1. **Learning Backlog** — Read `backlog/learning_backlog.json`
   - Any items older than 48h unassigned? → Flag
2. **Source Queue** — Check `research/raw/` for unprocessed files
   - Items > 24h unprocessed? → Schedule processing
3. **Competitor Staleness** — Read `market/competitors.md`
   - Last updated > 7 days? → Queue refresh
4. **Failed Research** — Check `memory/` for error logs
   - Any retryable failures? → Re-queue
5. **Review Status** — Check `review/awaiting_marketing/`
   - Any packets > 24h without disposition? → Alert Beacon
6. **Nothing to do?** → Reply `HEARTBEAT_OK`

## Rules
- Do NOT perform long crawling during heartbeat
- Do NOT write to review directories during heartbeat
- Heartbeat is a state reconciler, not a worker
```

#### [NEW] `customers/_template/workspace/TOOLS.md`

```markdown
# TOOLS.md - Research Agent Tool Policy

## Allowed Tools
- `web_search` — For market research
- `web_fetch` — For fetching specific URLs from sources_allowlist
- `file_read` — Within this workspace only
- `file_write` — Within this workspace only

## Blocked Tools
- `publish` — Must go through review pipeline
- `exec` — Requires explicit approval
- `discord_post` — Publishing is Publisher agent's role

## Source Policy
- Only fetch from URLs in `market/sources_allowlist.md`
- Search queries must relate to customer's industry taxonomy
```

---

### 1.3 Lock Tool Access Per Agent Class

#### [MODIFY] [CONOPS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/CONOPS.md)

Add a new **Section 6.1: Agent Sandbox Policies** table:

```markdown
### 6.1 Agent Sandbox Policies

| Agent Class | Allowed Tools | Blocked Tools | Sandbox Profile |
|:------------|:-------------|:-------------|:---------------|
| **Customer Research** | web_search, web_fetch, file_read, file_write (own workspace) | publish, exec, discord_post | `research-sandbox` |
| **Head of Marketing** | file_read (all marketing), file_write (review dirs), spawn (specialists) | exec (unless sandboxed) | `supervisor-sandbox` |
| **Publisher** | file_read (approved dir), file_write (dashboard), publish_to_dashboard | web_search, web_fetch, exec | `publisher-sandbox` |
| **Coding (Matrix)** | exec (sandboxed), file_read/write (matrix-web) | publish, discord_post | `builder-sandbox` |
```

---

### 1.4 Enable Required Hooks

#### [NEW] `config/hooks/marketing-lifecycle.json`

```json
{
  "hooks": [
    {
      "name": "customer-bootstrap",
      "event": "agent:bootstrap",
      "description": "Inject customer-specific files on agent session start",
      "handler": "scripts/hooks/customer-bootstrap.js",
      "config": {
        "injectFiles": [
          "market/ICP.md",
          "market/taxonomy.md",
          "market/competitors.md",
          "backlog/learning_backlog.json"
        ]
      }
    },
    {
      "name": "review-state-transition",
      "event": "file:write",
      "description": "Stamp metadata when files move between review directories",
      "handler": "scripts/hooks/review-state-stamp.js",
      "filter": {
        "pathContains": "review/"
      }
    },
    {
      "name": "workspace-validation",
      "event": "gateway:startup",
      "description": "Validate all customer workspaces and pending cron jobs",
      "handler": "scripts/hooks/workspace-validator.js"
    }
  ]
}
```

#### Coding Guidance for Hook Handlers

**File:** `scripts/hooks/review-state-stamp.js` [NEW]

```javascript
/**
 * review-state-stamp.js
 * 
 * When a file is written to any review/ subdirectory, stamp it with:
 * - transition timestamp
 * - source state → target state
 * - agent that performed the transition
 * 
 * This creates an audit trail for every review state change.
 */

export default function onFileWrite(event) {
  const { filePath, agent } = event;
  
  // Detect which review lane the file landed in
  const reviewLanes = ['awaiting_marketing', 'awaiting_human', 'approved', 'rejected'];
  const lane = reviewLanes.find(l => filePath.includes(`review/${l}`));
  
  if (!lane) return; // Not a review directory write
  
  // Read existing content, add audit metadata
  const content = JSON.parse(fs.readFileSync(filePath, 'utf8'));
  
  if (!content._audit) content._audit = [];
  
  content._audit.push({
    timestamp: new Date().toISOString(),
    state: lane,
    agent: agent,
    previousState: content._currentState || 'new'
  });
  
  content._currentState = lane;
  content._lastTransition = new Date().toISOString();
  
  fs.writeFileSync(filePath, JSON.stringify(content, null, 2));
}
```

---

## Phase 2 — Implement the Content Pipeline

### 2.1 Research Packet Schema

**Goal:** Standardize the data contract between research agents and the review loop.

#### [NEW] `headwave-marketing/schemas/research-packet.schema.json`

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "ResearchPacket",
  "type": "object",
  "required": ["id", "customerId", "type", "title", "createdAt", "createdBy", "status", "sources", "content"],
  "properties": {
    "id": {
      "type": "string",
      "pattern": "^packet-[a-z0-9-]+-\\d{8}-\\d{3}$",
      "description": "e.g. packet-neurgear-20260312-001"
    },
    "customerId": {
      "type": "string",
      "description": "Customer identifier matching customers/{id}"
    },
    "type": {
      "type": "string",
      "enum": ["market_pulse", "competitive_intel", "research_brief", "content_draft"]
    },
    "title": { "type": "string", "minLength": 1, "maxLength": 200 },
    "createdAt": { "type": "string", "format": "date-time" },
    "createdBy": { "type": "string", "description": "Agent ID that created this packet" },
    "status": {
      "type": "string",
      "enum": ["draft", "awaiting_marketing", "awaiting_human", "approved", "rejected", "published"]
    },
    "sources": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["url", "title", "accessedAt"],
        "properties": {
          "url": { "type": "string", "format": "uri" },
          "title": { "type": "string" },
          "accessedAt": { "type": "string", "format": "date-time" },
          "snippet": { "type": "string" }
        }
      },
      "minItems": 1
    },
    "content": {
      "type": "object",
      "required": ["markdown"],
      "properties": {
        "markdown": { "type": "string", "description": "Full report body in markdown" },
        "executiveSummary": { "type": "string", "maxLength": 500 },
        "keyFindings": { "type": "array", "items": { "type": "string" } },
        "actionItems": { "type": "array", "items": { "type": "string" } }
      }
    },
    "review": {
      "type": "object",
      "properties": {
        "marketingDisposition": {
          "type": "object",
          "properties": {
            "decision": { "type": "string", "enum": ["approved", "rejected", "revision_requested"] },
            "reviewer": { "type": "string" },
            "timestamp": { "type": "string", "format": "date-time" },
            "notes": { "type": "string" }
          }
        },
        "humanDisposition": {
          "type": "object",
          "properties": {
            "decision": { "type": "string", "enum": ["approved", "rejected", "revision_requested"] },
            "reviewer": { "type": "string" },
            "timestamp": { "type": "string", "format": "date-time" },
            "notes": { "type": "string" }
          }
        }
      }
    },
    "_audit": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "timestamp": { "type": "string", "format": "date-time" },
          "state": { "type": "string" },
          "agent": { "type": "string" },
          "previousState": { "type": "string" }
        }
      }
    }
  }
}
```

#### Testing Guidance — Schema Validation

**File:** `headwave-marketing/tests/unit/research-packet-schema.test.ts` [NEW]

```typescript
import { describe, it, expect } from 'vitest';
import Ajv from 'ajv';
import addFormats from 'ajv-formats';
import schema from '../../schemas/research-packet.schema.json';

describe('ResearchPacket Schema', () => {
  const ajv = new Ajv();
  addFormats(ajv);
  const validate = ajv.compile(schema);
  
  it('accepts a valid research packet', () => {
    const packet = {
      id: 'packet-neurgear-20260312-001',
      customerId: 'neurgear',
      type: 'market_pulse',
      title: 'NeurGear VNS Market Q1 2026',
      createdAt: '2026-03-12T10:00:00Z',
      createdBy: 'neurmarketing',
      status: 'draft',
      sources: [
        { url: 'https://example.com/article', title: 'VNS Market Growth', accessedAt: '2026-03-12T09:30:00Z' }
      ],
      content: {
        markdown: '# NeurGear Market Pulse\n\nKey findings...',
        executiveSummary: 'VNS market growing 12% CAGR',
        keyFindings: ['Finding 1'],
        actionItems: ['Action 1']
      }
    };
    expect(validate(packet)).toBe(true);
  });
  
  it('rejects packet without sources', () => {
    const packet = {
      id: 'packet-neurgear-20260312-002',
      customerId: 'neurgear',
      type: 'market_pulse',
      title: 'Test',
      createdAt: '2026-03-12T10:00:00Z',
      createdBy: 'neurmarketing',
      status: 'draft',
      sources: [],
      content: { markdown: 'test' }
    };
    expect(validate(packet)).toBe(false);
  });
  
  it('rejects invalid status values', () => {
    const packet = {
      /* ...valid fields... */
      status: 'unknown_status'
    };
    expect(validate(packet)).toBe(false);
  });
});
```

**Run command:**
```bash
cd /app/data/workspace-main/headwave-marketing && npx vitest run tests/unit/research-packet-schema.test.ts
```

---

### 2.2 Content Pipeline — Using OpenClaw Prose + Lobster

> [!IMPORTANT]
> **Prerequisites:** Both plugins must be enabled in `openclaw.json` (already done):
> - `plugins.entries.open-prose.enabled: true`
> - `plugins.entries.lobster.enabled: true`
> - `tools.alsoAllow: ["lobster", "llm-task"]`
> 
> Restart the Gateway after enabling.

**Architecture Split:**
- **Prose** (`.prose` files) = Multi-agent research orchestration (parallel sessions, editorial loops)
- **Lobster** (`.lobster` YAML files) = Deterministic CLI pipeline for review → publish with approval gates

#### Pipeline 1: Research & Draft — Prose Program

**File:** `workflows/prose/market-research.prose` [NEW]

```prose
# Market Research Pipeline — {customer} Customer Agent
#
# Parallel research from multiple angles, synthesis, draft generation,
# and editorial review loop. Output: validated research packet.
#
# Usage: /prose run workflows/prose/market-research.prose

input customer: "Customer ID to research for"
input workspace: "Path to customer agent workspace"

agent researcher:
  model: sonnet
  skills: ["web-search"]
  prompt: """
You are a market research specialist for {customer}.
Read market/taxonomy.md and market/sources_allowlist.md for scope.
1. Find authoritative sources
2. Identify key facts and statistics
3. Note competitive developments
4. Cite every source with URL and access date
Return structured research with citations.
"""

agent analyst:
  model: opus
  prompt: """
You are a competitive intelligence analyst.
Read market/competitors.md for the competitive landscape.
Compare new findings against known competitor positions.
Identify strategic implications and actionable insights.
"""

agent writer:
  model: opus
  prompt: """
You are a professional market report writer.
Use schemas/reports/professional.md as your template.
Write clear, engaging, sourced content.
Output must conform to schemas/research-packet.schema.json.
"""

agent editor:
  model: sonnet
  persist: true
  prompt: """
You are Beacon's quality gate. Review for:
- Source quality (are claims backed by URLs?)
- Accuracy (do findings match source material?)
- Completeness (executive summary, key findings, action items present?)
- Schema compliance (valid research-packet.schema.json?)
Verdict: READY / NEEDS_REVISION with specific feedback.
"""

# Phase 1: Parallel research from multiple angles
session "Starting market research for {customer}"

parallel:
  market_intel = session: researcher
    prompt: """
Research current market developments for {customer}.
Read {workspace}/market/taxonomy.md for keywords.
Read {workspace}/market/sources_allowlist.md for approved sources.
Find: state of the art, recent developments, key players, statistics.
"""

  competitive_scan = session: analyst
    prompt: """
Competitive intelligence scan for {customer}.
Read {workspace}/market/competitors.md for known competitors.
Find: competitor moves, new entrants, pricing changes, product launches.
"""

  trend_watch = session: researcher
    prompt: """
Industry trend research for {customer}.
Find: emerging trends, regulatory changes, technology shifts.
Look for surprising or counterintuitive findings.
"""

# Phase 2: Synthesize into research brief
let synthesis = session "Synthesize all research into unified brief"
  prompt: """
Combine all research into a structured brief:
1. Key thesis / top finding
2. Supporting evidence ranked by strength
3. Competitive implications
4. Recommended action items
"""
  context: { market_intel, competitive_scan, trend_watch }

# Phase 3: Generate research packet
let draft = session: writer
  prompt: """
Generate a research packet for {customer}.
Follow schemas/reports/professional.md template.
Include: executive summary, key findings, sources, action items.
Output as JSON conforming to schemas/research-packet.schema.json.
Write to {workspace}/research/compilations/
"""
  context: synthesis

# Phase 4: Editorial review loop
session: editor
  prompt: "Beginning quality review. I'll track revisions."

loop until **the research packet is READY** (max: 3):
  let critique = resume: editor
    prompt: """
Review this research packet:
1. Are all claims sourced with URLs?
2. Does it follow the professional report template?
3. Is the executive summary under 500 chars?
4. Are key findings actionable?
Verdict: READY / NEEDS_REVISION
"""
    context: draft

  if **the packet needs revision**:
    draft = session: writer
      prompt: """
Revise the packet based on editorial feedback.
Address each point specifically.
Maintain source citations.
"""
      context: { draft, critique }

# Phase 5: Drop to review queue
output packet = draft
session "Write validated packet to {workspace}/review/awaiting_marketing/"
  context: draft
```

#### Pipeline 2: Review → Publish — Lobster Workflow

**File:** `workflows/lobster/review-to-publish.lobster` [NEW]

```yaml
name: review-to-publish
args:
  customer:
    description: "Customer ID"
  packet_id:
    description: "Research packet ID"
steps:
  - id: validate_packet
    command: node scripts/validate-packet.js --customer $customer --packet $packet_id --json
    description: "Validate packet against schema before review"

  - id: marketing_review
    command: node scripts/review-disposition.js --customer $customer --packet $packet_id --lane marketing --json
    stdin: $validate_packet.stdout
    approval: required
    description: "Beacon reviews and approves/rejects"

  - id: human_review
    command: node scripts/review-disposition.js --customer $customer --packet $packet_id --lane human --json
    stdin: $marketing_review.stdout
    approval: required
    condition: $marketing_review.approved
    description: "Charlie reviews and approves/rejects"

  - id: publish
    command: node scripts/publish-to-dashboard.js --customer $customer --packet $packet_id --json
    stdin: $human_review.stdout
    condition: $human_review.approved
    description: "Transform approved packet to dashboard artifact"
```

**How it's invoked by Beacon (via Lobster tool call):**

```json
{
  "action": "run",
  "pipeline": "workflows/lobster/review-to-publish.lobster",
  "argsJson": "{\"customer\":\"neurgear\",\"packet_id\":\"packet-neurgear-20260312-001\"}",
  "timeoutMs": 60000
}
```

**On approval pause → resume:**

```json
{
  "action": "resume",
  "token": "<resumeToken from marketing_review>",
  "approve": true
}
```

#### Why This Replaces the Custom JS Pipeline

| Concern | Custom `market-research-runner.js` | Prose + Lobster |
|:--------|:----------------------------------|:----------------|
| **Parallel research** | Sequential steps only | Native `parallel:` blocks |
| **Editorial loop** | Manual file-move logic | `loop until` with editor agent |
| **Approval gates** | Custom state machine | Built-in `approval: required` |
| **Resume after pause** | Custom state file + `--resume` flag | Durable `resumeToken` from runtime |
| **Audit trail** | Custom `_audit` array | Runtime logs in `.prose/runs/` |
| **Agent memory** | None between steps | Persistent agents across sessions |

> [!NOTE]
> The helper scripts (`validate-packet.js`, `review-disposition.js`, `publish-to-dashboard.js`) are thin CLI wrappers that read/write JSON. They're what Lobster chains together. The research-packet schema and review-queue three-lane model remain unchanged.

### 2.3 Review Disposition CLI

**Goal:** Create a clean state machine for moving packets between review lanes. This replaces the old `review-queue.js` with a thin CLI wrapper (`scripts/review-disposition.js`) that Lobster can call.

**Valid Transitions:**
- `awaiting_marketing` → `awaiting_human`, `rejected`
- `awaiting_human` → `approved`, `rejected`
- `approved` → `published`
- `rejected` → `awaiting_marketing` (resubmission)

---

## Phase 3 — E2E Orchestration & Publisher

### 3.1 Beacon Orchestration (`beacon-orchestrate.prose`)

Beacon serves as the Head of Marketing. Instead of direct research, Beacon orchestrates the pipeline:
1. Validates customer workspace health (stale backlogs)
2. Triggers `market-research.prose` for the specific customer
3. Reviews the generated packet for quality
4. Triggers `review-to-publish.lobster` for approved packets

### 3.2 Cron Scheduling (`cron-schedule.json`)

Pipelines are driven by a centralized cron configuration `config/cron-schedule.json`:
- **Staggered Research:** Customer agents run market-pulse research on staggered days (Mon/Wed/Fri vs Tue/Thu)
- **Daily Orchestration:** Beacon runs `beacon-orchestrate.prose` every weekday afternoon
- **Health Checks:** Daily workspace validation

### 3.3 Publisher Agent

The `publisher` agent is responsible for the final steps of the pipeline, transforming approved research into dashboard-renderable artifacts.

**Configuration (`openclaw.json`):**
```json
{
  "id": "publisher",
  "name": "Publisher",
  "workspace": "/app/data/workspace-main",
  "tools": { "alsoAllow": ["lobster"] },
  "identity": { "emoji": "📰" }
}
```

**Workflow:**
- Handled by `scripts/publish-to-dashboard.js`
- Reads from `review/approved/`
- Transforms schema to dashboard artifact
- Updates `dashboard/published_index.json`
- Appends audit trail entry

#### Pipeline 2: `approved_packet_to_dashboard`

#### [NEW] `workflows/lobster/approved-to-dashboard.md`

```text
validate_approval_status
→ transform_to_dashboard_schema
→ generate_renderable_files
→ verify_referential_integrity
→ publish_to_portal
→ update_manifest
→ update_audit_log
```

#### Coding Guidance — Dashboard Transform

**File:** `headwave-marketing/src/pipeline/dashboard-publisher.js` [NEW]

```javascript
/**
 * dashboard-publisher.js
 * 
 * Transforms approved research packets into dashboard-renderable artifacts.
 * 
 * Input: research-packet JSON from review/approved/
 * Output: 
 *   - Markdown report for portal rendering
 *   - JSON entry for published_index.json
 *   - Updated publish_manifest.json
 */

export function transformToDashboard(packet) {
  // Validate packet has approved_for_publish status
  if (packet.status !== 'approved_for_publish') {
    throw new Error(`Cannot publish: status is ${packet.status}`);
  }
  
  return {
    // For portal rendering
    markdown: renderMarkdownReport(packet),
    // For API/dashboard JSON
    dashboardEntry: {
      id: packet.id,
      customerId: packet.customerId,
      title: packet.title,
      type: packet.type,
      publishedAt: new Date().toISOString(),
      summary: packet.content.executiveSummary,
      keyFindings: packet.content.keyFindings,
      sourceCount: packet.sources.length,
      reportPath: `reports/${packet.customerId}/${packet.id}.md`
    }
  };
}

function renderMarkdownReport(packet) {
  // Use professional.md template structure
  return `# ${packet.title}

**By HeadWave Marketing** | ${new Date().toISOString().split('T')[0]}

---

## Executive Summary

${packet.content.executiveSummary}

---

## Key Findings

${packet.content.keyFindings.map((f, i) => `${i + 1}. ${f}`).join('\n')}

---

## Detailed Analysis

${packet.content.markdown}

---

## Action Items

${packet.content.actionItems.map((a, i) => `${i + 1}. ${a}`).join('\n')}

---

## Sources

${packet.sources.map((s, i) => `${i + 1}. [${s.title}](${s.url}) — Accessed ${s.accessedAt}`).join('\n')}

---

*Generated by HeadWave Marketing — A MyHeadWave Company*
`;
}
```

### 4.2 Publish Manifest

#### [NEW] `headwave-marketing/schemas/publish-manifest.schema.json`

```json
{
  "title": "PublishManifest",
  "type": "object",
  "required": ["version", "lastUpdated", "entries"],
  "properties": {
    "version": { "type": "string" },
    "lastUpdated": { "type": "string", "format": "date-time" },
    "entries": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["packetId", "customerId", "publishedAt", "reportPath"],
        "properties": {
          "packetId": { "type": "string" },
          "customerId": { "type": "string" },
          "publishedAt": { "type": "string", "format": "date-time" },
          "reportPath": { "type": "string" },
          "dashboardVisible": { "type": "boolean" },
          "checksum": { "type": "string" }
        }
      }
    }
  }
}
```

---

## Phase 5 — End-to-End Validation Harness

### 5.1 Workspace Contract Tests

**File:** `headwave-marketing/tests/integration/workspace-contract.test.ts` [NEW]

```typescript
describe('Workspace Contract', () => {
  it('creates workspace with all required files on customer signup', () => {
    // Given: a new customer config
    // When: scaffold-customer-workspace runs
    // Then: SOUL.md, AGENTS.md, HEARTBEAT.md, TOOLS.md exist
    // And: all state JSON files are valid
    // And: directory structure matches template
  });
  
  it('heartbeat config exists and is valid', () => {
    // HEARTBEAT.md contains all required checklist items
  });
  
  it('tool policy matches research agent class', () => {
    // TOOLS.md contains correct allowlist/blocklist
  });
});
```

### 5.2 Research Workflow Tests

**File:** `headwave-marketing/tests/integration/research-pipeline.test.ts` [NEW]

```typescript
describe('Research Pipeline', () => {
  it('produces a valid research packet from fixture data', async () => {
    // Given: fixture customer with fixture source list
    // When: pipeline runs
    // Then: packet validates against schema
    // And: packet lands in review/awaiting_marketing/
  });
  
  it('does not publish without approval', async () => {
    // Given: completed pipeline
    // Then: no files in dashboard/ or approved/
  });
  
  it('handles fetch failure gracefully', async () => {
    // Given: a source that returns 404
    // Then: error logged, pipeline continues with remaining sources
  });
});
```

### 5.3 Review Workflow Tests

**File:** `headwave-marketing/tests/integration/review-workflow.test.ts` [NEW]

```typescript
describe('Review Workflow', () => {
  it('marketing review creates decision artifact', () => {
    // Given: packet in awaiting_marketing
    // When: Beacon approves
    // Then: decision artifact created, packet moves to awaiting_human
  });
  
  it('rejected packets route back to backlog', () => {
    // Given: packet in awaiting_marketing
    // When: Beacon rejects
    // Then: packet in rejected/, backlog updated
  });
  
  it('only approved_for_publish packets invoke publisher', () => {
    // awaiting_marketing cannot skip to published
    // awaiting_human cannot skip to published
  });
});
```

### 5.4 Publisher Tests

**File:** `headwave-marketing/tests/integration/publisher.test.ts` [NEW]

```typescript
describe('Publisher', () => {
  it('generates dashboard JSON from approved packet', () => {
    // Schema validates
    // Dashboard entry has all required fields
  });
  
  it('renders markdown report matching professional template', () => {
    // Contains: Executive Summary, Key Findings, Sources
  });
  
  it('updates publish manifest', () => {
    // Manifest entry added, lastUpdated bumped
  });
  
  it('rejects non-approved packets', () => {
    // Throws on status !== 'approved_for_publish'
  });
});
```

### 5.5 Failure Injection Tests

**File:** `headwave-marketing/tests/integration/failure-injection.test.ts` [NEW]

```typescript
describe('Failure Injection', () => {
  it('handles web fetch failure', async () => {
    // Source returns 500 → error logged, pipeline continues
  });
  
  it('handles malformed source', async () => {
    // Source returns garbage → skip, log warning
  });
  
  it('handles missing workspace file', () => {
    // Delete taxonomy.md → pipeline errors with clear message
  });
  
  it('handles duplicate publish request', () => {
    // Publish same packet twice → idempotent, no duplicate
  });
  
  it('heartbeat surfaces action needed after failure', () => {
    // After pipeline failure → heartbeat reports issue
  });
});
```

### 5.6 Acceptance Criteria — Full Chain Test

**File:** `headwave-marketing/tests/e2e/full-chain.test.ts` [NEW]

```text
signup
→ workspace provisioned               (workspace-contract test)
→ customer agent heartbeat active      (heartbeat state file exists)
→ research workflow runs               (pipeline-state.json shows complete)
→ review packet created                (file in review/awaiting_marketing/)
→ marketing agent disposition recorded (decision artifact exists)
→ human approval recorded              (file moved to review/approved/)
→ dashboard artifact rendered          (markdown report exists)
→ dashboard entry visible              (publish_manifest.json has entry)
→ audit trail complete                 (_audit array has all transitions)
```

**Run all tests:**
```bash
cd /app/data/workspace-main/headwave-marketing && npx vitest run
```

---

## Cleanup-As-You-Go Strategy

> [!IMPORTANT]
> Every sprint builds new structure AND migrates existing content into it. Never leave orphans behind. The rule: **if you build a new home for something, migrate the old thing in the same PR.**

### Cleanup Inventory — What Exists and Where It Goes

The `headwave-marketing/` root currently has **46 loose markdown files** and **51 total files** that should be classified and routed:

#### Category 1: Customer-Specific Content → Migrate to Customer Agent Workspaces

These files are customer-specific content living in Beacon's root. They belong in the customer agent workspace under `research/` or `review/`.

| File | Customer | Destination |
|:-----|:---------|:-----------|
| [neurgear-blog-post.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/neurgear-blog-post.md) | NeurGear | `customers/neurgear-agent/research/compilations/` |
| [neurgear-social-posts.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/neurgear-social-posts.md) | NeurGear | `customers/neurgear-agent/research/compilations/` |
| [neurgear-welcome-email.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/neurgear-welcome-email.md) | NeurGear | `customers/neurgear-agent/research/compilations/` |
| [neurgear-quick-start.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/neurgear-quick-start.md) | NeurGear | `customers/neurgear-agent/research/notes/` |
| [NEURGEAR_FAQ.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/NEURGEAR_FAQ.md) | NeurGear | `customers/neurgear-agent/market/` |
| [CC-001-clawpile-story.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/CC-001-clawpile-story.md) | ClawPile | `customers/clawpile-agent/research/compilations/` |
| [linkedin-drafts.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/linkedin-drafts.md) | General | `customers/headwave-agent/research/compilations/` |
| [linkedin-sales-features.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/linkedin-sales-features.md) | General | `customers/headwave-agent/market/` |
| [market-pulse.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/workflows/market-pulse.md) (root) | All | Archive — replaced by per-customer pipeline output |
| [weekly-sales-research.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/weekly-sales-research.md) | General | `customers/headwave-agent/research/notes/` |

#### Category 2: Backlog Variants → Consolidate into Structured JSON

Four separate backlog files exist today. The new architecture uses `backlog/learning_backlog.json` and `backlog/content_queue.json` per customer agent.

| File | Action |
|:-----|:-------|
| [backlog.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/clawpile/backlog.md) | Migrate active items to customer `content_queue.json`, archive rest |
| [backlog-cron.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/backlog-cron.md) | Extract cron schedules to `config/cron-schedule.json`, archive |
| [backlog-full.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/matrix-web/backlog-full.md) | Migrate to `content_queue.json` partitioned by customer, archive |
| [backlog-per-agents.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/backlog-per-agents.md) | Migrate agent-specific items to respective agent backlogs, archive |
| [memory/backlog-P0.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/matrix-web/memory/backlog-P0.md) | Migrate high-priority items to `learning_backlog.json`, archive |

#### Category 3: Beacon-Specific Operational Docs → Keep But Consolidate

| File | Action |
|:-----|:-------|
| [SOUL.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/SOUL.md), [IDENTITY.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/IDENTITY.md), [AGENTS.md](file:///home/chacker/projects/agent_env_openclaw/AGENTS.md), [HEARTBEAT.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/HEARTBEAT.md), [TOOLS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/TOOLS.md), [USER.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/USER.md) | **Keep** — Core identity files |
| [GOALS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/GOALS.md), [BLOCKS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/BLOCKS.md) | **Keep** — Operational tracking |
| [CUSTOMERS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/CUSTOMERS.md) | **Keep** — Customer registry |
| [DESIGN.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/DESIGN.md) (22KB) | **Review** — Extract actionable items to backlog, archive design decisions to `docs/` |
| [STRUCTURE.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/STRUCTURE.md), [SETUP.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/SETUP.md), [OPS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/CONOPS.md) | Consolidate into one `OPERATIONS.md` |
| [TEAM.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/TEAM.md), [DELEGATE.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/DELEGATE.md), [AGENT_CONTEXT.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/AGENT_CONTEXT.md) | Consolidate into [AGENTS.md](file:///home/chacker/projects/agent_env_openclaw/AGENTS.md) or [TEAM.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/TEAM.md) |
| [ONBOARDING.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/ONBOARDING.md) | Move to `docs/` |
| [SHARED-STACK-IMPLEMENTATION.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/SHARED-STACK-IMPLEMENTATION.md) | Move to `docs/` |

#### Category 4: One-Off Content / Stale Artifacts → Archive

| File | Action |
|:-----|:-------|
| [OPTIMIZE-001-report.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/OPTIMIZE-001-report.md) | Move to `archive/reports/` |
| [TASK-FOR-BEACON.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/TASK-FOR-BEACON.md) | Delete if completed, archive if not |
| [SUCCESS-PLAN.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/SUCCESS-PLAN.md) | Move to `docs/planning/` |
| [REPLIES.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/REPLIES.md) | Archive — replaced by review-queue system |
| [feedback.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/feedback.md) | Archive — replaced by review-queue feedback |
| [healthcheck.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/healthcheck.md) | Merge into [HEARTBEAT.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/HEARTBEAT.md) |
| [inbound-content-strategy.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/inbound-content-strategy.md) | Move to `docs/strategy/` |
| [learning-plan.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/learning-plan.md) | Migrate to `learning_backlog.json` |
| [outbound-log.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/outbound-log.md) | Archive |
| [pricing.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/pricing.md), [service-offerings.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/service-offerings.md), [service-pricing.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/service-pricing.md) | Move to `customers/headwave/` (parent company info) |
| [sync.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/sync.md) | Archive |
| [test-research.json](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/test-research.json) | Delete (test artifact) |
| [content-system-spec.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/content-system-spec.md) | **Keep** — superseded eventually by new schemas but valuable reference |

#### Category 5: Scattered Market Pulse Files → Consolidate

Market pulse files exist in 3+ locations:
- [headwave-marketing/market-pulse.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/market-pulse.md) (root)
- `headwave-marketing/reports/market-pulse-*.md`
- `headwave-marketing/customers/{name}/briefs/market-pulse-*.md`
- `customers/headwave/market-pulse-*.md`

**New canonical location:** Pipeline output → `customers/{name}-agent/review/` → approved → dashboard

#### Category 6: Ad-Hoc Cron → Migrate to Pipeline + Schedule

| Current | Replacement |
|:--------|:-----------|
| Cron spawns specialists every 30min for ad-hoc research | Pipeline-triggered research via `market-research-runner.js` on cron schedule |
| No quality gate before Discord post | Three-lane review gate required |
| [MARKETING-AGENTS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/MARKETING-AGENTS.md) cron config | `config/cron-schedule.json` centralized config |

### Cleanup Scripts

#### [NEW] `scripts/migrate-to-workspaces.js`

A migration script that the implementing agent runs once per customer during Sprint 1 to move existing customer content into the new workspace structure:

```javascript
/**
 * migrate-to-workspaces.js
 * 
 * One-time migration: moves existing customer-specific content from
 * headwave-marketing/ root and customers/ into the new agent workspace.
 * 
 * Usage: node scripts/migrate-to-workspaces.js <customer-id> [--dry-run]
 * 
 * Behavior:
 * 1. Maps existing files to new workspace paths (see MIGRATION_MAP)
 * 2. Copies files to new locations (preserving originals)
 * 3. Generates migration-report.json with what moved where
 * 4. On second run with --commit: moves originals to archive/pre-migration/
 * 
 * NEVER deletes files. Uses archive/ as the safe destination for originals.
 */

const MIGRATION_MAP = {
  'neurgear': {
    sources: [
      { from: 'neurgear-blog-post.md', to: 'research/compilations/' },
      { from: 'neurgear-social-posts.md', to: 'research/compilations/' },
      { from: 'neurgear-welcome-email.md', to: 'research/compilations/' },
      { from: 'NEURGEAR_FAQ.md', to: 'market/' },
    ],
    briefs: 'customers/neurgear/briefs/',
    dossiers: 'customers/neurgear/',
  },
  // ... clawpile, resilientgrid, headwave
};
```

#### [MODIFY] `scripts/cohesion-audit.js` — Extend Whitelist

The existing cohesion-audit script needs to be updated to:
1. **Whitelist new workspace directories** so scaffolded agent workspaces aren't flagged as slop
2. **Flag files it finds in old locations** that should have been migrated
3. **Report migration completeness** as a metric

```javascript
// Add to cohesion-audit.js whitelist
const WORKSPACE_DIRS = [
  'customers/*-agent/',  // New agent workspaces
  'config/hooks/',       // Lifecycle hooks
  'config/cron-schedule.json',
  'workflows/lobster/',  // Pipeline definitions
];

// Add migration check
function checkMigrationCompleteness() {
  const oldLocations = [
    'neurgear-blog-post.md', 'neurgear-social-posts.md',
    'backlog-cron.md', 'backlog-full.md', 'backlog-per-agents.md'
  ];
  const unmigrated = oldLocations.filter(f => fs.existsSync(path.join(ROOT, f)));
  return { migratedPct: ((oldLocations.length - unmigrated.length) / oldLocations.length * 100).toFixed(0), unmigrated };
}
```

### Cleanup Test — Post-Migration Validation

#### [NEW] `headwave-marketing/tests/unit/migration-completeness.test.ts`

```typescript
describe('Migration Completeness', () => {
  it('no customer-specific content remains in headwave-marketing/ root', () => {
    const customerFiles = ['neurgear-blog-post.md', 'neurgear-social-posts.md',
      'neurgear-welcome-email.md', 'CC-001-clawpile-story.md', 'linkedin-drafts.md'];
    for (const file of customerFiles) {
      expect(fs.existsSync(path.join(MARKETING_ROOT, file))).toBe(false);
    }
  });
  
  it('no redundant backlog files remain', () => {
    const redundant = ['backlog-cron.md', 'backlog-full.md', 'backlog-per-agents.md'];
    for (const file of redundant) {
      expect(fs.existsSync(path.join(MARKETING_ROOT, file))).toBe(false);
    }
  });
  
  it('all migrated content exists in new workspace locations', () => {
    // Verify files were actually copied before originals were archived
  });
  
  it('archive/pre-migration/ contains originals', () => {
    // Safety check: originals should be preserved, never deleted
  });
});
```

---

## Implementation Sequence

### Sprint 1 — Foundation + Cleanup Phase 1
- [ ] Create agent class templates (`customers/_template/workspace/`)
- [ ] Create workspace scaffolding script (`scripts/scaffold-customer-workspace.js`)
- [ ] Add per-agent sandbox/tool policy docs
- [ ] Add structured state files (learning_backlog, content_queue, published_index)
- [ ] Write workspace contract tests
- [ ] Prove one customer agent workspace can be created
- [ ] **🧹 CLEANUP: Run `migrate-to-workspaces.js` for neurgear (pilot)**
- [ ] **🧹 CLEANUP: Move customer-specific content from Beacon root to neurgear-agent workspace**
- [ ] **🧹 CLEANUP: Consolidate STRUCTURE.md + SETUP.md + OPS.md → OPERATIONS.md**
- [ ] **🧹 CLEANUP: Move one-off stale artifacts to `archive/`** (OPTIMIZE-001-report.md, REPLIES.md, feedback.md, sync.md)
- [ ] **🧹 CLEANUP: Delete [test-research.json](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/test-research.json) (test artifact in root)**
- [ ] **🧹 CLEANUP: Update cohesion-audit.js whitelist for new workspace dirs**

### Sprint 2 — Pipeline + Cleanup Phase 2
- [ ] Define research-packet schema
- [ ] Implement first Lobster workflow: research → review packet
- [ ] Upgrade [review-queue.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/review-queue.js) to three-lane model
- [ ] Add Head of Marketing daily digest cron config
- [ ] Create 1:1 review packet schema and generator
- [ ] Write pipeline and review workflow tests
- [ ] **🧹 CLEANUP: Consolidate 4 backlog files into structured JSON per customer**
- [ ] **🧹 CLEANUP: Extract cron schedules from [backlog-cron.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/backlog-cron.md) into `config/cron-schedule.json`**
- [ ] **🧹 CLEANUP: Migrate remaining customers (resilientgrid, clawpile) to new workspace structure**
- [ ] **🧹 CLEANUP: Archive old [MARKETING-AGENTS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/MARKETING-AGENTS.md) cron config (replaced by centralized schedule)**
- [ ] **🧹 CLEANUP: Move scattered market pulse files to canonical pipeline output location**
- [ ] **🧹 CLEANUP: Deprecate ad-hoc specialist spawning in HEARTBEAT.md** (replaced by pipeline trigger)

### Sprint 3 — Publish + Cleanup Phase 3
- [ ] Create publisher agent SOUL/AGENTS/TOOLS
- [ ] Implement publish workflow (approved → dashboard)
- [ ] Add approval gates
- [ ] Add audit log / manifest
- [ ] Add failure handling and retry markers
- [ ] Write publisher and failure-injection tests
- [ ] **🧹 CLEANUP: Move pricing.md, service-offerings.md, service-pricing.md to `customers/headwave/`**
- [ ] **🧹 CLEANUP: Move strategy docs to `docs/` (inbound-content-strategy.md, SUCCESS-PLAN.md)**
- [ ] **🧹 CLEANUP: Merge healthcheck.md into HEARTBEAT.md**
- [ ] **🧹 CLEANUP: Merge ONBOARDING.md + SHARED-STACK-IMPLEMENTATION.md into `docs/`**
- [ ] **🧹 CLEANUP: Archive `pending-review/` old-format items** (replaced by three-lane queue)

### Sprint 4 — End-to-End Validation + Final Cleanup
- [ ] Build full-chain e2e test
- [ ] Test with neurgear, resilientgrid, clawpile as fixture customers
- [ ] Measure: cost per pipeline run, review queue depth, false approval rate, stale research rate
- [ ] Performance optimization
- [ ] **🧹 CLEANUP: Run migration-completeness test — verify 0 customer content in Beacon root**
- [ ] **🧹 CLEANUP: Run cohesion-audit — target score ≥ 90**
- [ ] **🧹 CLEANUP: Verify all existing tests still pass after migrations**
- [ ] **🧹 CLEANUP: Write MIGRATION-COMPLETE.md documenting what moved where**
- [ ] **🧹 CLEANUP: Review `archive/pre-migration/` — confirm nothing was lost**

---

## Key Design Principle Summary

| Primitive | Purpose | Anti-pattern |
|:----------|:--------|:------------|
| **Heartbeat** | Agent self-maintenance and issue surfacing | ❌ Do not run pipelines in heartbeat |
| **Cron** | Exact cadences and supervisory scheduling | ❌ Do not use for tasks needing agent memory |
| **Lobster** | Deterministic business pipeline | ❌ Do not let agents improvise publish flow |
| **Hooks** | Lifecycle glue (bootstrap, state transitions) | ❌ Do not put business logic in hooks |
| **Structured files** | Memory spine (JSON state, schemas) | ❌ Do not rely on chat as memory |
| **Approvals** | Mandatory gate before publish | ❌ Never skip marketing → human → publish |

---

## Files Summary

### New Files
| File | Purpose |
|:-----|:--------|
| `customers/_template/workspace/*` | Agent workspace template (SOUL, AGENTS, HEARTBEAT, TOOLS) |
| `scripts/scaffold-customer-workspace.js` | Workspace bootstrapping |
| `config/hooks/marketing-lifecycle.json` | Hook definitions |
| `scripts/hooks/review-state-stamp.js` | Review audit trail hook |
| `scripts/hooks/customer-bootstrap.js` | Agent bootstrap hook |
| `scripts/hooks/workspace-validator.js` | Startup validation hook |
| `headwave-marketing/schemas/research-packet.schema.json` | Research packet schema |
| `headwave-marketing/schemas/review-packet-1on1.schema.json` | 1:1 review packet schema |
| `headwave-marketing/schemas/publish-manifest.schema.json` | Publish manifest schema |
| `headwave-marketing/src/pipeline/market-research-runner.js` | Pipeline runner |
| `headwave-marketing/src/pipeline/dashboard-publisher.js` | Dashboard transform/publish |
| `headwave-marketing/publisher/SOUL.md` | Publisher agent identity |
| `workflows/lobster/market-research-to-review.md` | Research pipeline definition |
| `workflows/lobster/approved-to-dashboard.md` | Publish pipeline definition |
| `config/cron-schedule.json` | Centralized cron schedule |
| `scripts/generate-1on1-packet.js` | 1:1 review packet generator |

### Modified Files
| File | Changes |
|:-----|:--------|
| [CONOPS.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/CONOPS.md) | Add Agent Sandbox Policies section |
| [headwave-marketing/cron/review-queue.js](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/cron/review-queue.js) | Add three-lane model, audit trail |
| [headwave-marketing/HEARTBEAT.md](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/HEARTBEAT.md) | Refactor for pipeline model |
| [customers/_template/config.yaml](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/customers/_template/config.yaml) | Extend with agent workspace reference |

### New Test Files
| File | Coverage |
|:-----|:---------|
| `tests/unit/workspace-scaffold.test.ts` | Workspace creation |
| `tests/unit/research-packet-schema.test.ts` | Schema validation |
| `tests/unit/review-queue-lanes.test.ts` | Three-lane transitions |
| `tests/integration/workspace-contract.test.ts` | Full workspace contract |
| `tests/integration/research-pipeline.test.ts` | Pipeline execution |
| `tests/integration/review-workflow.test.ts` | Review state machine |
| `tests/integration/publisher.test.ts` | Dashboard rendering |
| `tests/integration/failure-injection.test.ts` | Error handling |
| `tests/e2e/full-chain.test.ts` | Signup-to-published chain |

### Existing Tests (Verified)
| File | Relevance |
|:-----|:----------|
| [tests/unit/workflow-state.test.ts](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/tests/unit/workflow-state.test.ts) | Validates existing workflow state — should still pass |
| [tests/unit/state-machine-sanity.test.ts](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/tests/unit/state-machine-sanity.test.ts) | Approval state machine — extend for new lanes |
| [tests/unit/weekly-report.test.ts](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/tests/unit/weekly-report.test.ts) | Report generation — should still pass |
| [tests/e2e/scheduling.e2e.test.ts](file:///home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/headwave-marketing/tests/e2e/scheduling.e2e.test.ts) | Scheduling tests — verify cron changes don't break |

**Run existing test suite to verify no regressions:**
```bash
cd /app/data/workspace-main/headwave-marketing && npx vitest run
```

---

## Verification Plan

### Automated Tests
1. **Unit tests** — `npx vitest run tests/unit/` — Schema validation, state transitions, scaffolding
2. **Integration tests** — `npx vitest run tests/integration/` — Pipeline execution, review workflow, publishing
3. **E2E tests** — `npx vitest run tests/e2e/` — Full signup-to-published chain
4. **Regression** — `npx vitest run` — All existing tests still pass

### Manual Verification
1. Run `node scripts/scaffold-customer-workspace.js neurgear` and inspect the created workspace
2. Verify the dashboard at `http://localhost:8080/dashboard/backlogs` shows the new review lanes
3. Have Charlie manually approve a packet through the `review/awaiting_human/` → `review/approved/` flow and confirm dashboard renders the report
