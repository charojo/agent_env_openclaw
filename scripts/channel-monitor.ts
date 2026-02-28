// Shim for channel-monitor.ts
// This file exists to satisfy dependencies looking for scripts/channel-monitor.ts in the root.
// It redirects to the actual implementation in the marketing workspace and handles CLI invocation.

import { runChannelMonitor, checkChannelsHealth } from '../upstream/openclaw_data/workspace-main/marketing/scripts/channel-monitor.js';

// If this shim is the main entry point, replicate the CLI logic of the original script.
const isMain = import.meta.url === `file://${process.argv[1]}`;
if (isMain) {
    const args = process.argv.slice(2);
    const command = args[0];

    if (command === 'health') {
        checkChannelsHealth();
    } else if (!command || command === 'monitor') {
        runChannelMonitor();
    } else {
        console.log(`
Channel Monitor (Shim)

Usage:
  channel-monitor.ts monitor    Start monitoring (default)
  channel-monitor.ts health     Run infrastructure health check
        `);
    }
}
