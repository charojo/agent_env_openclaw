#!/bin/bash

# 1. Setup Windows Paths
WIN_USER=$(/mnt/c/Windows/System32/whoami.exe | cut -d'\' -f2 | tr -d '\r')
WIN_HOME="/mnt/c/Users/$WIN_USER"
GEMINI_DIR="$WIN_HOME/.gemini"
ROAMING_DIR="$WIN_HOME/AppData/Roaming/Antigravity"
LOCAL_DIR="$WIN_HOME/AppData/Local/Antigravity-Server"

THRESHOLD_MB=500

echo "-------------------------------------------------------"
echo "STEP 1: SYSTEM DIAGNOSTIC (User: $WIN_USER)"
echo "-------------------------------------------------------"

check_size() {
    if [ -d "$1" ]; then
        size=$(du -sh "$1" 2>/dev/null | cut -f1)
        echo "FOUND: $1 ($size)"
    else
        echo "NOT FOUND: $1"
    fi
}

check_size "$ROAMING_DIR"
check_size "$GEMINI_DIR"
check_size "$LOCAL_DIR"

echo "-------------------------------------------------------"
echo "STEP 2: BATCH PRUNING"
echo "-------------------------------------------------------"

if [ -d "$GEMINI_DIR" ]; then
    # Get current size in MB
    CURRENT_MB=$(du -sm "$GEMINI_DIR" | cut -f1)

    if [ "$CURRENT_MB" -gt "$THRESHOLD_MB" ]; then
        echo "ALERT: .gemini is ${CURRENT_MB}MB (Limit: ${THRESHOLD_MB}MB)"
        read -p "Run high-speed batch prune? (y/N): " confirm
        
        if [[ "$confirm" =~ ^[Yy]$ ]]; then
            echo "Calculating deletion list... please wait (this can take a minute)..."
            
            # This version calculates the list ONCE and deletes until the target is met
            # %T@ = timestamp, %k = size in KB, %p = path
            find "$GEMINI_DIR" -type f -printf "%T@ %k %p\n" | sort -n | while read -r time kb path; do
                rm -f "$path"
                
                # Update our local counter so we don't have to call 'du' (which is slow)
                (( CURRENT_MB -= kb / 1024 ))
                
                if [ "$CURRENT_MB" -le "$THRESHOLD_MB" ]; then
                    echo "SUCCESS: Target reached."
                    break
                fi
            done
            echo "Final check: $(du -sh "$GEMINI_DIR" | cut -f1)"
        else
            echo "Cleanup skipped."
        fi
    else
        echo "Size is within healthy limits."
    fi
fi

echo "If all else fails, wsl--shutdown, uninstall antigravity from Windows, search for 'antigravity' in the Windows and WSL2 and hard delete, run 'chkdsk C: /f /r' and reboot. Then reinstall and this ps1 script to e2fsck the partition."
exit 0