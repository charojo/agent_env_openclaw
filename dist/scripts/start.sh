#!/bin/bash
# 1. Wait for the system to settle
sleep 40

# 2. Use absolute paths for everything
cd /home/chacker/projects/agent_env_openclaw/dist/scripts || exit

# 3. Log the start
echo "Restarting OpenClaw agents at $(date)" >> /home/chacker/boot_history.log

# 4. Fire your specific watcher
nohup ./run.sh > /dev/null 2>&1 &

#disown
tail -f /dev/null
