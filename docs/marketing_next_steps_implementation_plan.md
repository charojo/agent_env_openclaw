# Marketing Pipeline — Next Steps Implementation Plan

This document outlines the design for post-onboarding capability expansions, focusing on customer self-service, automated intelligence gathering, and streamlined approval workflows.

---

## 1. Self-Service Agent Tuning

### Current State & Reuse Opportunities
The existing `/dashboard/agents` view is an admin-centric "Strategic Control Center" that exposes raw `SOUL.md` and `IDENTITY.md` files in a code editor component. 
**Reuse Opportunity:** We can reuse the right-hand `ReactMarkdown` preview pane from `app/dashboard/agents/page.tsx` for the new customer view, allowing them to see a read-only live preview of their agent's soul as they adjust form sliders.

### Proposed Design
Create a Customer-Facing Agent Tuning view (`/dashboard/tuning`):
- **GUI-Driven Inputs:** Instead of a raw markdown text editor, provide user-friendly form fields:
  - Brand Voice (Slider: 1=Highly Professional, 10=Very Casual)
  - Core Focus Areas (Tag Input)
  - Target Audience description
- **Backend File Mutation:** When saved, the Next.js API route (`/api/tuning`) translates these into a structured rewrite of the agent's isolated `SOUL.md`.

#### [SNIPPET] Backend Mutation (`/api/tuning/route.ts`)
```typescript
// Example snippet for rewriting the SOUL.md file safely
import fs from 'fs';
import path from 'path';

export async function POST(req: Request) {
  const { slug, voice, focusAreas, audience } = await req.json();
  const soulPath = path.resolve(`../../customers/${slug}-agent/SOUL.md`);
  
  const newSoul = `# Agent Identity
You are the lead marketer for ${slug}.
**Voice & Tone:** ${voice} / 10 (1=Formal, 10=Casual)
**Core Focus:** ${focusAreas.join(", ")}
**Target Audience:** ${audience}
`;

  fs.writeFileSync(soulPath, newSoul);
  return Response.json({ success: true });
}
```

---

## 2. Automated Competitor Discovery

### Current State
During the onboarding step, the system relies entirely on the customer to manually provide competitor URLs.

### Proposed Design
Integrate an automated discovery phase into the native `customer-onboarding.lobster` pipeline.

#### [NEW] `workflows/prose/discover-competitors.prose`
```prose
task discover_competitors:
  description: "Find top 3 competitors for a given company and industry."
  inputs:
    company: string
    industry: string
  steps:
    - action: exec
      tool: search_web
      args:
        query: "top competitors to {{company}} in {{industry}} industry"
    - action: model
      prompt: "Extract the top 3 competitor URLs from the search results."
  outputs:
    competitors_list: string
```

#### Pipeline Integration
Modify `customer-onboarding.lobster` to run this Prose program *before* the context injection step.

#### [SNIPPET] Updating `inject-context.js`
```javascript
// Merge user-provided and AI-discovered competitors
const userCompetitors = payload.competitors || [];
const aiCompetitors = payload.aiDiscoveredCompetitors.split('\n');

// Deduplicate and save
const allCompetitors = [...new Set([...userCompetitors, ...aiCompetitors])];
const content = `# Competitors\n${allCompetitors.map(c => `- ${c}`).join('\n')}`;
fs.writeFileSync(path.join(marketDir, 'competitors.md'), content);
```

---

## 3. Simplified Approval GUI

### Current State & Reuse Opportunities
Approvals currently rely on the dense `/dashboard/backlogs` page which aggregates all operational tasks across units.
**Reuse Opportunity:** We can reuse the `ReactMarkdown` renderer and the basic card structure from `backlogs`, but strip away the complex tabbing (ClawPile, Wave Incubator) and priority badges.

### Proposed Design
Create a dedicated Review Queue (`/dashboard/approvals`):
- **Laser Focus:** Exclusively reads from `customers/{slug}-agent/review/awaiting_human/`.
- **Clean UI:** Left pane lists drafts; right pane renders the markdown.
- **Action Buttons:** `Approve` (moves to `approved/`) or `Request Changes` (moves to `rejected/` and appends feedback).

#### [SNIPPET] Frontend Approval Action
```javascript
const handleApprove = async (filename) => {
  await fetch(`/api/approvals`, {
    method: 'POST',
    body: JSON.stringify({ slug, filename, action: 'approve' })
  });
  // API uses fs.rename() to move from awaiting_human/ to approved/
};
```

---

## 4. Cleanup Operations

To simplify the workflows and reduce technical debt as we roll this out:
1. **Remove Old Form Modals:** Delete any legacy React modals handling "Quick Approvals" in scattered components, centralizing exclusively on `/dashboard/approvals`.
2. **Deprecate Extraneous Backlog Tabs:** If marketing is moved to its own approval GUI, remove the 'Marketing' tab from the global `/dashboard/backlogs` page to prevent split-brain workflows.
3. **Purge Old Search Scripts:** Delete any legacy Node.js web-scraping scripts previously used ad-hoc, forcing all intelligence gathering through the new `discover-competitors.prose` pipeline.

---

## 5. End-to-End Validation Plan (Sample: Robotics Industry)

To ensure this architecture works flawlessly, we will run the following E2E Validation Scenario:

### Scenario: Onboarding "RoboMender", an Industrial Robotics Startup

**Step 1: Customer Signup & Capture**
- User logs into the Next.js portal.
- Submits Onboarding Wizard:
  - **Company:** RoboMender
  - **Industry:** Industrial Robotics Maintenance
  - **Website:** https://robomender.tech
  - *(Leave Competitors blank to test Discovery)*

**Step 2: Engine Provisioning & Discovery**
- Verify `/api/provision-agent` triggers `customer-onboarding.lobster`.
- Verify `discover-competitors.prose` accurately searches the web and identifies 3 robotics competitors (e.g., Fanuc, ABB, Kuka).
- Verify `inject-context.js` successfully writes these AI-discovered competitors to `customers/robomender-agent/market/competitors.md`.

**Step 3: Content Generation & Tuning**
- Customer navigates to `/dashboard/tuning` and sets Brand Voice to "Highly Technical / Engineering Focused".
- Trigger the scheduled Cron job for market research.
- Verify the generated draft in `review/awaiting_human/` reflects the highly technical tone requested.

**Step 4: User Acceptance (Approval GUI)**
- Customer navigates to `/dashboard/approvals`.
- Views the draft robotics article.
- Clicks "Request Changes" with feedback: *"Focus more on predictive maintenance."*
- Verify the file is moved to `review/rejected/` with the feedback appended to the header.

**Step 5: Rerun & Final Publish**
- Trigger pipeline again.
- Verify the agent generates a V2 incorporating the "predictive maintenance" constraint.
- Customer clicks "Approve". 
- Verify Publisher agent moves it to the Dashboard and Next.js successfully renders the final "RoboMender Market Pulse" report.
