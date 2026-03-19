---
description: Deterministic Market Research & Intelligence Extraction (V2)
---

# Market Research Pipeline V2

This workflow ensures consistent, deduplicated research for a specific topic.

## Steps

1. **Fingerprint Check**
   // turbo
   Check if topic has been researched recently: `node /home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/marketing-intelligence/scripts/check_fingerprint.js --topic "{{topic}}"`

2. **Source Discovery**
   // turbo
   Scan for latest articles and news: `claw-web-search --query "{{topic}} market pulse 2026"`

3. **In-Depth Fetching**
   // turbo
   Fetch content from top 3 results: `claw-web-fetch --urls "{{search_results}}"`

4. **Strategic Extraction**
   // turbo
   Extract marketing angles and competitors: `node /home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/marketing-intelligence/scripts/extract_intelligence.js`

5. **Deduplication Guard**
   // turbo
   Add new fingerprint: `node /home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/marketing-intelligence/scripts/add_fingerprint.js --topic "{{topic}}"`

6. **Review Submission**
   // turbo
   Move structured brief to review lane: `mv research_packet.json /home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/workspace-main/customers/{{slug}}-agent/review/awaiting_marketing/brief_{{date}}.json`

## Acceptance Criteria
- [ ] `research_packet.json` exists and is valid.
- [ ] No duplicate research performed if fingerprint exists.
- [ ] Artifact is visible in `awaiting_marketing` folder.
