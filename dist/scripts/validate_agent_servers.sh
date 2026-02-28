#!/bin/bash
# validate_agent_servers.sh
# Post-install validation for OpenClaw agent servers.
# Checks: API key, OAuth, tools (summarize, blogwatcher), cron jobs.
# Exit code: 0 = all pass, 1 = failures detected.

CONTAINER="compose-gateway-1"
FAILURES=0

pass() { echo "  ✅ $1"; }
fail() { echo "  ❌ $1"; FAILURES=$((FAILURES + 1)); }
warn() { echo "  ⚠️  $1"; }
section() { echo ""; echo "━━━ $1 ━━━"; }

# Extended PATH for Go tools inside the container
CONTAINER_PATH='export PATH=$PATH:/usr/local/go/bin:/home/node/go/bin;'

# -----------------------------------------------------------
section "1. Container Health"
# -----------------------------------------------------------
if docker ps --format '{{.Names}}' | grep -q "$CONTAINER"; then
    pass "Container $CONTAINER is running"
else
    fail "Container $CONTAINER is NOT running"
    echo "❌ Cannot continue without the container. Run ./dist/scripts/run.sh first."
    exit 1
fi

# -----------------------------------------------------------
section "2. Auth — API Key (minimax → writer agent)"
# -----------------------------------------------------------
API_PROBE=$(docker exec "$CONTAINER" openclaw models status --probe --probe-provider minimax 2>&1)
if echo "$API_PROBE" | grep -q 'ok ·'; then
    pass "MiniMax API key is valid and working"
else
    fail "MiniMax API key probe FAILED"
    echo "      Fix: Check MINIMAX_API_KEY in dist/configs/gateway.env"
fi

# -----------------------------------------------------------
section "3. Auth — OAuth (minimax-portal → coder agent)"
# -----------------------------------------------------------
OAUTH_PROBE=$(docker exec "$CONTAINER" openclaw models status --probe --probe-provider minimax-portal 2>&1)
if echo "$OAUTH_PROBE" | grep -q 'ok ·'; then
    pass "MiniMax OAuth token is valid and working"
else
    OAUTH_STATUS=$(docker exec "$CONTAINER" openclaw models status 2>&1)
    if echo "$OAUTH_STATUS" | grep -q 'ok expires'; then
        warn "OAuth token exists but live probe failed (may be transient)"
    else
        fail "MiniMax OAuth is NOT authorized"
        echo "      Fix: docker exec -it $CONTAINER openclaw models auth login --provider minimax-portal"
    fi
fi

# -----------------------------------------------------------
section "4. Tools — summarize"
# -----------------------------------------------------------
if docker exec "$CONTAINER" bash -c "$CONTAINER_PATH npx summarize --version" >/dev/null 2>&1; then
    pass "summarize is installed"
else
    fail "summarize is NOT installed"
    echo "      Fix: ./dist/scripts/setup-marketing-tools.sh"
fi

# -----------------------------------------------------------
section "5. Tools — blogwatcher"
# -----------------------------------------------------------
if docker exec "$CONTAINER" bash -c "$CONTAINER_PATH which blogwatcher" >/dev/null 2>&1; then
    pass "blogwatcher is installed"
else
    fail "blogwatcher is NOT installed"
    echo "      Fix: ./dist/scripts/setup-marketing-tools.sh"
fi

# -----------------------------------------------------------
section "6. Cron Jobs"
# -----------------------------------------------------------
CRON_JSON=$(docker exec "$CONTAINER" openclaw cron list --json 2>/dev/null)
TOTAL_JOBS=$(echo "$CRON_JSON" | node -e "const d=JSON.parse(require('fs').readFileSync('/dev/stdin','utf-8')); console.log(d.jobs.length);" 2>/dev/null || echo "0")

if [ "$TOTAL_JOBS" -gt 0 ]; then
    pass "$TOTAL_JOBS cron job(s) registered"

    # Show breakdown by agent
    echo "$CRON_JSON" | node -e "
      const d = JSON.parse(require('fs').readFileSync('/dev/stdin','utf-8'));
      const byAgent = {};
      d.jobs.forEach(j => {
        const key = j.agentId || 'default';
        if (!byAgent[key]) byAgent[key] = [];
        byAgent[key].push({ name: j.name, enabled: j.enabled });
      });
      for (const [agent, jobs] of Object.entries(byAgent)) {
        const authType = ['writer', 'neurmarketing', 'resilientmarketing', 'clawmarketing', 'axon', 'matrix', 'beacon'].includes(agent) ? 'API key' : 
                         (['coder', 'atom', 'clawpile'].includes(agent) ? 'OAuth' : 'unknown');
        console.log('      Agent: ' + agent + ' (' + authType + ')');
        jobs.forEach(j => {
          const status = j.enabled ? '✅' : '⏸️';
          console.log('        ' + status + ' ' + j.name);
        });
      }
    " 2>/dev/null

    # Check: any jobs using invalid agent IDs?
    INVALID=$(echo "$CRON_JSON" | node -e "
      const d = JSON.parse(require('fs').readFileSync('/dev/stdin','utf-8'));
      const valid = ['coder', 'writer', 'atom', 'clawpile', 'neurmarketing', 'resilientmarketing', 'clawmarketing', 'axon', 'matrix', 'beacon'];
      const bad = d.jobs.filter(j => j.agentId && !valid.includes(j.agentId));
      if (bad.length) { bad.forEach(j => console.log(j.name + ' → ' + j.agentId)); process.exit(1); }
    " 2>/dev/null)
    if [ $? -ne 0 ]; then
        fail "Cron jobs with INVALID agent IDs detected (will fall back to coder/OAuth):"
        echo "$INVALID" | while read line; do echo "        $line"; done
        echo "      Fix: Valid agent IDs are: writer, coder, atom, axon, matrix, beacon, clawpile, etc."
    else
        pass "All cron jobs use valid agent IDs"
    fi
else
    fail "No cron jobs registered"
    echo "      Fix: cd upstream/openclaw_data/workspace-main/marketing/scripts && npx tsx sync-crons.ts"
fi

# -----------------------------------------------------------
section "7. Gateway RPC"
# -----------------------------------------------------------
GW_STATUS=$(docker exec "$CONTAINER" openclaw gateway status 2>&1)
if echo "$GW_STATUS" | grep -q "RPC probe: ok"; then
    pass "Gateway RPC probe is healthy"
else
    warn "Gateway RPC probe may have issues"
    echo "      $(echo "$GW_STATUS" | grep 'RPC probe')"
    echo "      Fix: docker exec $CONTAINER openclaw doctor --fix"
fi

# -----------------------------------------------------------
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if [ "$FAILURES" -eq 0 ]; then
    echo "✅ All checks passed!"
else
    echo "❌ $FAILURES check(s) failed. See above for fixes."
fi
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

exit $FAILURES
