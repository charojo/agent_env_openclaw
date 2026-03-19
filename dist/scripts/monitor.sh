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

# CSV Header if it doesn't exist
if [ ! -f "$STATS_CSV" ]; then
    echo "Timestamp,Host_CPU,Host_MEM,DiskSpace_Perc,LoadAvg,Gateway_CPU,Gateway_MEM,vLLM_CPU,vLLM_MEM,GPU_VRAM,GPU_Temp,Ollama_CPU,Ollama_MEM,Swap_Used_MiB,Swap_Perc,Zombies,Host_DiskSpace_Perc,IO_Util_Perc" > "$STATS_CSV"
fi

read_disk_stats() {
  # Get time spent doing I/Os (field 13 in /proc/diskstats)
  grep " sdd " /proc/diskstats | awk '{print $13}'
}

calc_io_util() {
    local prev=$1 curr=$2 interval=$3
    if [ -z "$prev" ] || [ -z "$curr" ]; then
        echo "0.0"
        return
    fi
    local diff=$((curr - prev))
    # interval is in seconds, for /proc/diskstats diff is in milliseconds
    # util = (diff_ms / interval_ms) * 100
    awk "BEGIN {printf \"%.1f\", ($diff / ($interval * 1000)) * 100}"
}

read_cpu_times() {
  # user nice system idle iowait irq softirq steal guest guest_nice
  awk '/^cpu /{print $2,$3,$4,$5,$6,$7,$8,$9,$10}' /proc/stat
}

calc_cpu_usage() {
  local prev=($1) curr=($2)

  local prev_idle=$((prev[3] + prev[4]))
  local curr_idle=$((curr[3] + curr[4]))

  local prev_nonidle=$((prev[0] + prev[1] + prev[2] + prev[5] + prev[6] + prev[7]))
  local curr_nonidle=$((curr[0] + curr[1] + curr[2] + curr[5] + curr[6] + curr[7]))

  local prev_total=$((prev_idle + prev_nonidle))
  local curr_total=$((curr_idle + curr_nonidle))

  local totald=$((curr_total - prev_total))
  local idled=$((curr_idle - prev_idle))

  if [ "$totald" -le 0 ]; then
    echo "0.0"
  else
    awk "BEGIN {printf \"%.1f\", ( ($totald - $idled) / $totald ) * 100}"
  fi
}

echo "================================================================================"
echo "  OpenClaw Monitor | Log: $MONITOR_LOG | CSV: $STATS_CSV"
echo "  Interval: ${INTERVAL}s | History Limit: 1 Hour (${MAX_SAMPLES} samples)"
echo "================================================================================"

# 1. Background: Stream logs to file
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
    
    # Get stats specifically for gateway and vllm containers
    GW_STATS=$(docker stats gateway --no-stream --format "{{.CPUPerc}},{{.MemUsage}}" 2>/dev/null || echo "0.0%,0B")
    VLLM_STATS=$(docker stats vllm --no-stream --format "{{.CPUPerc}},{{.MemUsage}}" 2>/dev/null || echo "0.0%,0B")
    
    GW_CPU=$(echo "$GW_STATS" | cut -d',' -f1 | sed 's/%//')
    GW_MEM=$(echo "$GW_STATS" | cut -d',' -f2 | awk '{print $1}')
    
    VLLM_CPU=$(echo "$VLLM_STATS" | cut -d',' -f1 | sed 's/%//')
    VLLM_MEM=$(echo "$VLLM_STATS" | cut -d',' -f2 | awk '{print $1}')
    
    # Get NVIDIA GPU stats
    VRAM=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>/dev/null || echo "0")
    GPU_TEMP=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader 2>/dev/null || echo "0")
    
    # Get Ollama stats
    OLLAMA_RAW=$(ps -C ollama -o %cpu,%mem --no-headers 2>/dev/null | awk '{cpu+=$1; mem+=$2} END {printf "%.1f,%.1f", cpu, mem}')
    OLL_CPU=$(echo "$OLLAMA_RAW" | cut -d',' -f1)
    OLL_CPU=${OLL_CPU:-0.0}
    OLL_MEM=$(echo "$OLLAMA_RAW" | cut -d',' -f2)
    OLL_MEM=${OLL_MEM:-0.0}

    # 4. Get Swap Stats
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

    # 5. Host Stats (CPU, Memory, Disk, Load)
    # Host CPU (from /proc/stat)
    CURR_CPU_RAW="$(read_cpu_times)"
    if [ -z "${PREV_CPU_RAW:-}" ]; then
      PREV_CPU_RAW="$CURR_CPU_RAW"
      HOST_CPU="0.0"
    else
      HOST_CPU="$(calc_cpu_usage "$PREV_CPU_RAW" "$CURR_CPU_RAW")"
      PREV_CPU_RAW="$CURR_CPU_RAW"
    fi
    
    HOST_MEM_RAW=$(free -m | grep Mem)
    HOST_MEM_USED=$(echo "$HOST_MEM_RAW" | awk '{print $3}')
    HOST_MEM_TOTAL=$(echo "$HOST_MEM_RAW" | awk '{print $2}')
    if [ "$HOST_MEM_TOTAL" -gt 0 ]; then
        HOST_MEM_PERC=$(awk "BEGIN {printf \"%.1f\", ($HOST_MEM_USED/$HOST_MEM_TOTAL)*100}")
    else
        HOST_MEM_PERC=0.0
    fi
    DISK_SPACE_PERC=$(df / | awk 'NR==2 {print $5}' | sed 's/%//')
    HOST_DISK_SPACE_PERC=$(df /mnt/c 2>/dev/null | awk 'NR==2 {print $5}' | sed 's/%//' || echo "0")
    
    CURR_DISK_IO_RAW="$(read_disk_stats)"
    if [ -z "${PREV_DISK_IO_RAW:-}" ]; then
      PREV_DISK_IO_RAW="$CURR_DISK_IO_RAW"
      IO_UTIL="0.0"
    else
      IO_UTIL="$(calc_io_util "$PREV_DISK_IO_RAW" "$CURR_DISK_IO_RAW" "$INTERVAL")"
      PREV_DISK_IO_RAW="$CURR_DISK_IO_RAW"
    fi

    LOAD_1M=$(cat /proc/loadavg | awk '{print $1}')

    # 6. Zombie Check
    ZOMBIE_COUNT=$(ps -eo state | grep -c '^Z' || echo "0")
    Z_COLOR="\033[0m"
    # Force the variable into a clean integer format using xargs to trim whitespace
    Z_INT=$(echo "$ZOMBIE_COUNT" | xargs)
    if [ "$Z_INT" -gt 0 ] 2>/dev/null; then Z_COLOR="\033[1;31m"; fi

    # 7. Alerts
    SW_COLOR="\033[1;36m"
    if (( $(echo "$SW_PERC > 80.0" | bc -l) )); then SW_COLOR="\033[1;31m"; fi # Red alert at 80%
    
    DISK_COLOR="\033[0m"
    if [ "$DISK_SPACE_PERC" -gt 85 ]; then DISK_COLOR="\033[1;31m"; fi
    
    HOST_DISK_COLOR="\033[0m"
    if [ "$HOST_DISK_SPACE_PERC" -gt 90 ]; then HOST_DISK_COLOR="\033[1;31m"; fi

    IO_COLOR="\033[0m"
    if (( $(echo "$IO_UTIL > 70.0" | bc -l) )); then IO_COLOR="\033[1;31m"; fi

    CPU_COLOR="\033[0m"
    if (( $(echo "$HOST_CPU > 85.0" | bc -l) )); then CPU_COLOR="\033[1;31m"; fi

    # 8. Generate CSV Line
    CSV_LINE="$TIMESTAMP,$HOST_CPU,$HOST_MEM_PERC,$DISK_SPACE_PERC,$LOAD_1M,$GW_CPU,$GW_MEM,$VLLM_CPU,$VLLM_MEM,$VRAM,$GPU_TEMP,$OLL_CPU,$OLL_MEM,$SW_USED_MIB,$SW_PERC,$ZOMBIE_COUNT,$HOST_DISK_SPACE_PERC,$IO_UTIL"
    echo "$CSV_LINE" >> "$STATS_CSV"
    
    # Rolling Log: Truncate to keep header + last MAX_SAMPLES
    (head -n 1 "$STATS_CSV"; tail -n $MAX_SAMPLES "$STATS_CSV") > "${STATS_CSV}.tmp" && mv "${STATS_CSV}.tmp" "$STATS_CSV"

    # Display status line in terminal
    echo -e "\r\033[1;36m$TIMESTAMP\033[0m | ${CPU_COLOR}CPU: ${HOST_CPU}%\033[0m | RAM: ${HOST_MEM_PERC}% | Load: $LOAD_1M | ${IO_COLOR}IO: ${IO_UTIL}%\033[0m | ${DISK_COLOR}Space: ${DISK_SPACE_PERC}%\033[0m | ${HOST_DISK_COLOR}H-Space: ${HOST_DISK_SPACE_PERC}%\033[0m | GW: ${GW_CPU}% / ${GW_MEM} | VLLM: ${VLLM_CPU}% / ${VLLM_MEM} | Ollama: ${OLL_CPU}% / ${OLL_MEM}% | GPU: ${VRAM}MiB / ${GPU_TEMP}°C | ${SW_COLOR}Swap: ${SW_USED_MIB}MiB (${SW_PERC}%)\033[0m${Z_COLOR} | Zombies: ${ZOMBIE_COUNT}\033[0m\033[K\c"
    
    sleep $INTERVAL
done
