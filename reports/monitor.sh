#!/usr/bin/env bash
# TEAR-IX Build Monitor
# Runs continuously, watches for changes, regenerates reports on build events

set -euo pipefail

PROJECT_ROOT="/home/jb/Desktop/ele-desk+cal/TEAR-IX"
REPORTS_DIR="$PROJECT_ROOT/reports"
MONITOR_LOG="$REPORTS_DIR/monitor.log"
PID_FILE="$REPORTS_DIR/monitor.pid"

mkdir -p "$REPORTS_DIR"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$MONITOR_LOG"
}

# Check if already running
if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
    log "Monitor already running (PID: $(cat "$PID_FILE"))"
    exit 1
fi

echo $$ > "$PID_FILE"
log "=== TEAR-IX Build Monitor Started (PID: $$) ==="

# Initial report generation
log "Generating initial reports..."
"$REPORTS_DIR/generate_reports.sh" >> "$MONITOR_LOG" 2>&1
log "Initial reports generated"

# Watch directories for changes
WATCH_DIRS=(
    "$PROJECT_ROOT/iso/scripts"
    "$PROJECT_ROOT/iso/overlays"
    "$PROJECT_ROOT/iso/config"
    "$PROJECT_ROOT/iso/hooks"
    "$PROJECT_ROOT/riscv/scripts"
    "$PROJECT_ROOT/riscv/stubs"
    "$PROJECT_ROOT/bootloader"
    "$PROJECT_ROOT/branding"
    "$PROJECT_ROOT/Makefile"
)

# Use inotifywait if available, otherwise poll
if command -v inotifywait >/dev/null 2>&1; then
    log "Using inotifywait for file monitoring"
    inotifywait -m -r -e modify,create,delete,move \
        "${WATCH_DIRS[@]}" 2>/dev/null | while read -r path event file; do
        log "Change detected: $path$file ($event)"
        sleep 2  # Debounce
        log "Regenerating reports..."
        "$REPORTS_DIR/generate_reports.sh" >> "$MONITOR_LOG" 2>&1
        log "Reports updated"
    done
else
    log "inotifywait not available, using polling (30s interval)"
    # Get initial file hashes
    declare -A FILE_HASHES
    update_hashes() {
        FILE_HASHES=()
        while IFS= read -r f; do
            FILE_HASHES["$f"]=$(sha256sum "$f" 2>/dev/null | cut -d' ' -f1)
        done < <(find "${WATCH_DIRS[@]}" -type f 2>/dev/null)
    }
    update_hashes
    
    while true; do
        sleep 30
        CHANGED=false
        while IFS= read -r f; do
            new_hash=$(sha256sum "$f" 2>/dev/null | cut -d' ' -f1)
            old_hash="${FILE_HASHES[$f]:-}"
            if [ "$new_hash" != "$old_hash" ]; then
                log "Change detected: $f"
                CHANGED=true
                FILE_HASHES["$f"]="$new_hash"
            fi
        done < <(find "${WATCH_DIRS[@]}" -type f 2>/dev/null)
        
        if [ "$CHANGED" = true ]; then
            log "Regenerating reports..."
            "$REPORTS_DIR/generate_reports.sh" >> "$MONITOR_LOG" 2>&1
            log "Reports updated"
        fi
    done
fi