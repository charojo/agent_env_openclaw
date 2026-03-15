# Marketing Agent Pipeline — Customer Onboarding & Rendering
**Implementation Plan**

This document outlines the end-to-end architecture for fully automating customer onboarding. It builds upon the native pipeline foundations established in the [`marketing_update_implementation_plan.md`](./marketing_update_implementation_plan.md) (Sprint A) and bridges the gap between the Next.js web portal (`matrix-web`) and the OpenClaw backend engine.

---

## 🏗️ Architecture Overview

The goal is to eliminate manual admin intervention when a new customer signs up. The pipeline flows as follows:

1. **Capture:** User signs up and fills out an onboarding form (Industry, Competitors, Keywords) via the Next.js portal.
2. **Provision:** The Next.js backend leverages the existing `scripts/scaffold-workspace.sh` to construct the isolated agent workspace.
3. **Register:** The backend dynamically registers the new agent in `openclaw.json` and schedules their pipeline in `cron-schedule.json`.
4. **Render:** The Next.js dashboard reads the Publisher agent's output (`dashboard/published_index.json`) to serve the finalized reports securely to the user.

---

## Phase 1 — Frontend Capture & Onboarding Wizard

**Goal:** Modify the Next.js application to capture the required agent intelligence parameters during signup.

### 1.1 Extend the Database Schema
Update `matrix-web/projects/website_green/prisma/schema.prisma` to link the User to a new `Company` or `AgentProfile` record.

#### [MODIFY] `prisma/schema.prisma`
```prisma
model User {
  id            String    @id @default(cuid())
  email         String    @unique
  password      String
  name          String?
  companies     Company[] // New relation
}

model Company {
  id          String   @id @default(cuid())
  slug        String   @unique // Used for agent workspace (e.g., 'neurgear')
  name        String
  industry    String
  website     String?
  keywords    String[]
  competitors String[]
  userId      String
  user        User     @relation(fields: [userId], references: [id])
  onboardedAt DateTime @default(now())
}
```
*Action:* Run `npx prisma db push` to synchronize.

### 1.2 Build the Onboarding View
Create `/dashboard/onboarding/page.tsx` to force users to complete their profile before accessing the dashboard. Capture: Company Name, Industry URL, Top 3 Competitors, and Core Keywords.

---

## Phase 2 — Backend Provisioning via Lobster Pipeline

**Goal:** Connect the Next.js API to a deterministic OpenClaw Lobster workflow to spin up the agent infrastructure, avoiding brittle `exec()` bash calls.

### 2.1 The `customer-onboarding.lobster` Pipeline
Instead of writing custom Node shell-out scripts, we define the onboarding sequence natively in OpenClaw.

#### [NEW] `workspace-main/workflows/lobster/customer-onboarding.lobster`
```yaml
name: "customer_onboarding_pipeline"
description: "End-to-end scaffolding and registration of a new marketing customer"

steps:
  - id: validate_onboarding_payload
    action: exec
    command: "node scripts/validate-onboarding-payload.js {{input.payload}}"

  - id: scaffold_workspace
    action: exec
    command: "./scripts/scaffold-workspace.sh {{input.slug}} '{{input.companyName}}'"
    depends_on: [validate_onboarding_payload]

  - id: inject_customer_context
    action: exec
    command: "node scripts/inject-context.js {{input.slug}} '{{input.competitors}}' '{{input.keywords}}'"
    depends_on: [scaffold_workspace]

  - id: register_agent_config
    action: exec
    command: "node scripts/system/register-agent.js {{input.slug}} '{{input.companyName}}'"
    depends_on: [inject_customer_context]

  - id: trigger_gateway_restart
    action: exec
    command: "./dist/scripts/openclaw.sh gateway restart"
    depends_on: [register_agent_config]
```

### 2.2 The Next.js Trigger Route
The frontend API simply kicks off the Lobster workflow via the OpenClaw API/CLI rather than managing the scaffolding directly.

#### [NEW] `matrix-web/projects/website_green/app/api/provision-agent/route.ts`

```typescript
import { NextResponse } from "next/server";
import { exec } from "child_process";
import { promisify } from "util";

const execAsync = promisify(exec);

export async function POST(req: Request) {
  const payload = await req.json();
  const payloadStr = JSON.stringify(payload).replace(/"/g, '\\"');
  
  try {
    // 1. Trigger the native Lobster pipeline rather than raw bash scripts
    // This provides durable execution, logging, and state tracking.
    const { stdout } = await execAsync(
      `openclaw lobster run workflows/lobster/customer-onboarding.lobster --input "payload=${payloadStr}"`
    );
    
    return NextResponse.json({ success: true, runId: stdout });
  } catch (error) {
    console.error("Lobster provisioning failed:", error);
    return NextResponse.json({ error: "Failed to provision workspace" }, { status: 500 });
  }
}
```

---

## Phase 3 — Registration Helper Scripts

**Goal:** Create the thin JSON-mutator scripts that the Lobster workflow chains together in Step 4.

### 3.1 `openclaw.json` Mutator
Called by the Lobster pipeline to register the agent dynamically.

#### [NEW] `scripts/system/register-agent.js`
```javascript
/**
 * register-agent.js
 * Injects a new customer agent block into openclaw.json and assigns it to Beacon.
 * Usage: node register-agent.js <slug> "<companyName>"
 */
import fs from 'fs';

const [,, slug, name] = process.argv;
const configPath = './openclaw.json';
const config = JSON.parse(fs.readFileSync(configPath, 'utf8'));

const agentId = `${slug}marketing`;

// 1. Add Agent Object if it doesn't exist
if (!config.agents.list.some(a => a.id === agentId)) {
  config.agents.list.push({
    id: agentId,
    name: `${name}Marketing`,
    workspace: `/app/data/workspace-main`,
    model: "minimax-portal/MiniMax-M2.5",
    identity: { emoji: "📈" }
  });
}

// 2. Add to Beacon's Subagents
const beacon = config.agents.list.find(a => a.id === 'beacon');
if (beacon && !beacon.subagents.allowAgents.includes(agentId)) {
  beacon.subagents.allowAgents.push(agentId);
}

fs.writeFileSync(configPath, JSON.stringify(config, null, 2));
```

### 3.2 Cron Schedule Mutator (Optional/Future)
Assign the new agent an automated pipeline heartbeat in `config/cron-schedule.json` via a similar mutator called as a final Lobster step.

---

## Phase 4 — Production Frontend Rendering

**Goal:** Display the finished, published marketing packets in the Next.js Dashboard.

### 4.1 Dashboard Marketing View
The Publisher agent from the previous sprint already writes finalized markdown files to `dashboard/` and updates a lightweight index file (`dashboard/published_index.json`). The Next.js frontend simply needs to read this index.

#### [NEW] `matrix-web/projects/website_green/app/dashboard/marketing/page.tsx`
```tsx
import fs from 'fs';
import path from 'path';

export default async function MarketingDashboard({ searchParams }) {
  const customerSlug = "neurgear"; // In prod, derive from authenticated user session
  
  // Read the index generated by the OpenClaw Publisher Agent
  const indexPath = path.resolve(`../../customers/${customerSlug}-agent/dashboard/published_index.json`);
  
  let reports = [];
  if (fs.existsSync(indexPath)) {
    reports = JSON.parse(fs.readFileSync(indexPath, 'utf8')).items;
  }
  
  return (
    <div className="p-8">
      <h1 className="text-2xl font-bold mb-6">Market Intelligence Reports</h1>
      <div className="grid gap-4">
        {reports.map(report => (
          <div key={report.id} className="border p-4 rounded bg-white shadow-sm">
            <h2 className="font-semibold">{report.title}</h2>
            <p className="text-sm text-gray-500">Published: {new Date(report.publishedAt).toLocaleDateString()}</p>
            {/* Link to dynamic route that renders the raw markdown */}
            <a href={`/dashboard/marketing/${report.id}`} className="text-blue-500 hover:underline">Read Report</a>
          </div>
        ))}
      </div>
    </div>
  );
}
```

---

## Phase 5 — Cleanup of Legacy Flows

Because onboarding was previously handled through disjointed scripts and manual discord setups, several files are now obsolete and present technical debt.

### 5.1 Deletions
Remove the following legacy onboarding files:
- `[DELETE]` `headwave-marketing/scripts/onboard-customer.cjs` (The old Node CLI that generated ad-hoc yaml files).
- `[DELETE]` `wave-incubator/hosting/nginx/html/live/signup.html` (Static legacy signup page).
- `[DELETE]` `wave-incubator/hosting/nginx/html/staging/signup.html`

### 5.2 Archive Migration
Move out-of-date SOP documentation out of active execution paths:
- Move `headwave-marketing/customers/robosys/onboarding.md` → `archive/`
- Review any `.md` SOPs in `axon/processes/` regarding manual onboarding and update them to simply reference "User completes web signup."

---

## Phase 6 — Next Step Considerations

As this automation pipeline matures, here are conceptual extensions to further expand the platform's capabilities:

1. **Self-Service Agent Tuning:** Allow customers to adjust their marketing agent's Voice, Tone, and Core Keywords directly from the Next.js dashboard, writing those changes back to the agent's isolated `SOUL.md` and `config.yaml`.
2. **Automated Competitor Discovery:** Enhance the `customer-onboarding.lobster` pipeline to automatically perform a deep-web search for competitors based on the provided industry and URL, rather than requiring the user to manually list them during signup.
3. **Approval GUI:** Build an interactive UI in the Next.js dashboard that allows the user to review drafts sitting in their `review/awaiting_human` queue. They could provide comments or click "Approve" to instantly unpause the Lobster pipeline, entirely removing the dependency on Discord for approvals.
4. **Billing & Usage Quotas:** Integrate a payment provider (like Stripe) into the onboarding flow, and dynamically throttle the `cron-schedule.json` execution frequency based on the customer's subscription tier.
