#!/bin/bash
## @DOC Monitor OpenClaw Gateway and vLLM resources with CSV logging and rolling history
# Usage: ./dist/scripts/monitor.sh

# Configuration
SCRIPT_DIR="$( cd "$( dirname "$(readlink -f "${BASH_SOURCE[0]}")" )" &> /dev/null && pwd )"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
COMPOSE_FILE="$SCRIPT_DIR/../compose/docker-compose.yml"
ENV_FILE="$PROJECT_ROOT/.env"
LOG_DIR="$PROJECT_ROOT/logs"
MONITOR_LOG="$LOG_DIR/monitor.log"
STATS_CSV="$LOG_DIR/resources.csv"
INTERVAL=10
MAX_SAMPLES=360 # 1 hour at 10s interval

# Ensure directories exist
mkdir -p "$LOG_DIR"

# Clean up any lingering background processes from previous runs
pkill -f "docker compose.*logs -f" 2>/dev/null
pkill -f "tail -f.*monitor.log" 2>/dev/null

# CSV Header if it doesn't exist (Updated with Swap)
# Note: If you want to force a header refresh, delete the CSV file first.
if [ ! -f "$STATS_CSV" ]; then
    echo "Timestamp,Gateway_CPU,Gateway_MEM,vLLM_CPU,vLLM_MEM,GPU_VRAM,Ollama_CPU,Ollama_MEM,Swap_Used_MiB,Swap_Perc" > "$STATS_CSV"
fi

echo "================================================================================"
echo "  OpenClaw Monitor | Log: $MONITOR_LOG | CSV: $STATS_CSV"
echo "  Interval: ${INTERVAL}s | History Limit: 1 Hour (${MAX_SAMPLES} samples)"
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

# 3. Foreground: Resource status polling
while true; do
    TIMESTAMP=$(date "+%Y-%m-%d %H:%M:%S")
    
    # Get stats for vllm and gateway
    DOCKER_STATS=$(docker stats --no-stream --format "{{.Name}},{{.CPUPerc}},{{.MemUsage}}" 2>/dev/null)
    
    GW_STATS=$(echo "$DOCKER_STATS" | grep "gateway" | head -n 1)
    VLLM_STATS=$(echo "$DOCKER_STATS" | grep "vllm" | head -n 1)
    
    GW_CPU=$(echo "$GW_STATS" | awk -F',' '{print $2}' | sed 's/%//' || echo "0")
    GW_MEM=$(echo "$GW_STATS" | awk -F',' '{print $3}' | awk '{print $1}' || echo "0")
    
    VLLM_CPU=$(echo "$VLLM_STATS" | awk -F',' '{print $2}' | sed 's/%//' || echo "0")
    VLLM_MEM=$(echo "$VLLM_STATS" | awk -F',' '{print $3}' | awk '{print $1}' || echo "0")
    
    # Get NVIDIA VRAM stats (Used MiB)
    VRAM=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>/dev/null || echo "0")
    
    # Get Ollama stats
    OLLAMA_RAW=$(ps -C ollama -o %cpu,%mem --no-headers 2>/dev/null | awk '{cpu+=$1; mem+=$2} END {printf "%.1f,%.1f", cpu, mem}')
    OLL_CPU=$(echo "$OLLAMA_RAW" | cut -d',' -f1)
    OLL_MEM=$(echo "$OLLAMA_RAW" | cut -d',' -f2)

    # 4. Get Swap Stats (Used MiB and Percent)
    SWAP_DATA=$(grep -E 'SwapTotal|SwapFree' /proc/meminfo | awk '{print $2}')
    SWAP_TOTAL=$(echo "$SWAP_DATA" | sed -n '1p')
    SWAP_FREE=$(echo "$SWAP_DATA" | sed -n '2p')
    
    if [ "$SWAP_TOTAL" -gt 0 ]; then
        SW_USED_KB=$((SWAP_TOTAL - SWAP_FREE))
        SW_USED_MIB=$((SW_USED_KB / 1024))
        SW_PERC=$(awk "BEGIN {printf \"%.1f\", ($SW_USED_KB / $SWAP_TOTAL) * 100}")
    else
        SW_USED_MIB=0
        SW_PERC=0
    fi

    # 5. Generate CSV Line
    CSV_LINE="$TIMESTAMP,$GW_CPU,$GW_MEM,$VLLM_CPU,$VLLM_MEM,$VRAM,$OLL_CPU,$OLL_MEM,$SW_USED_MIB,$SW_PERC"
    echo "$CSV_LINE" >> "$STATS_CSV"
    
    # 6. Rolling Log: Truncate to keep header + last MAX_SAMPLES
    (head -n 1 "$STATS_CSV"; tail -n $MAX_SAMPLES "$STATS_CSV") > "${STATS_CSV}.tmp" && mv "${STATS_CSV}.tmp" "$STATS_CSV"

    # Display status line in terminal
    echo -e "\r\033[1;36m$TIMESTAMP\033[0m | GW: ${GW_CPU}% / ${GW_MEM} | vLLM: ${VLLM_CPU}% / ${VLLM_MEM} | VRAM: ${VRAM}MiB | Ollama: ${OLL_CPU}% / ${OLL_MEM}% | Swap: ${SW_USED_MIB}MiB (${SW_PERC}%)   "
    
    sleep $INTERVAL
done
