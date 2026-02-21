#!/bin/bash
## @DOC Monitor OpenClaw Gateway and vLLM logs and resource usage

# Configuration
COMPOSE_FILE="dist/compose/docker-compose.yml"
ENV_FILE=".env"
LOG_DIR="logs"
MONITOR_LOG="$LOG_DIR/monitor.log"

# Clean up any lingering background processes from previous runs
pkill -f "docker compose.*logs -f" 2>/dev/null
pkill -f "tail -f.*monitor.log" 2>/dev/null

mkdir -p "$LOG_DIR"
# Wipe the log file for a clean start
> "$MONITOR_LOG"

echo "================================================================================"
echo "  OpenClaw Monitor | Log: $MONITOR_LOG"
echo "================================================================================"

# 1. Background: Stream interlaced logs to file
docker compose -f "$COMPOSE_FILE" --env-file "$ENV_FILE" logs -f gateway vllm > "$MONITOR_LOG" 2>&1 &
STREAM_PID=$!

# 2. Background: Tail log file to terminal
tail -f "$MONITOR_LOG" &
TAIL_PID=$!

cleanup() {
    echo -e "\nStopping monitor..."
    kill $STREAM_PID $TAIL_PID 2>/dev/null
    exit
}
trap cleanup SIGINT SIGTERM

# 3. Foreground: Periodic single-line resource status
while true; do
    TIMESTAMP=$(date "+%H:%M:%S")
    # Get stats for vllm and gateway in one line
    STATS=$(docker stats --no-stream --format "{{.Name}}: CPU {{.CPUPerc}} MEM {{.MemUsage}}" | tr '\n' ' | ' | sed 's/ | $//')
    # Get NVIDIA VRAM stats
    VRAM=$(nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader,nounits | awk -F', ' '{print $1"/"$2"MiB"}')
    echo -e "\n\033[1;36m$TIMESTAMP\033[0m $STATS | \033[1;32mGPU VRAM: $VRAM\033[0m"
    sleep 30
done
