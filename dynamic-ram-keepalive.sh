#!/bin/bash

TARGET_PCT=22
DREMPEL_PCT=20
RAMDISK_DIR="/mnt/ramdisk"
KEEPALIVE_FILE="$RAMDISK_DIR/keepalive.bin"
MAX_KEEPALIVE_MIB=2600
MIN_AVAILABLE_MIB=512
LOCKFILE="/var/run/dynamic-ram-keepalive.lock"
BASE_DIR="/home/ubuntu/oracle-keep-alive"
CONFIG_FILE="$BASE_DIR/config.conf"
LOGFILE="$BASE_DIR/keepalive.log"
ALERT_LOG="$BASE_DIR/memory_alerts.log"
HISTFILE="$BASE_DIR/mem_history.log"
MAX_LOG_LINES=200

# Laad configuratie uit install.sh indien aanwezig
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
fi

# 1. Voorkom dubbele runs met flock
exec 200>"$LOCKFILE"
flock -n 200 || exit 0

log_to() {
    local target="$1"
    local msg="$2"
    local ts
    ts=$(date "+%Y-%m-%d %H:%M:%S")
    echo "[$ts] $msg" >> "$target"
    chown ubuntu:ubuntu "$target" 2>/dev/null || true
    if [ "$(wc -l < "$target" 2>/dev/null || echo 0)" -gt "$MAX_LOG_LINES" ]; then
        tail -n "$MAX_LOG_LINES" "$target" > "${target}.tmp" && mv "${target}.tmp" "$target"
        chown ubuntu:ubuntu "$target" 2>/dev/null || true
    fi
}

# Zorg dat ramfs gemount is
if ! mountpoint -q "$RAMDISK_DIR"; then
    mkdir -p "$RAMDISK_DIR"
    mount -t ramfs ramfs "$RAMDISK_DIR"
    log_to "$LOGFILE" "ramfs opnieuw gemount op $RAMDISK_DIR"
fi

# Huidige grootte van keepalive.bin in MiB
if [ -f "$KEEPALIVE_FILE" ]; then
    CURRENT_FILE_MIB=$(du -sm "$KEEPALIVE_FILE" | awk '{print $1}')
else
    CURRENT_FILE_MIB=0
fi

# Totaal, gebruikt en beschikbaar RAM in MiB uitlezen
read TOTAL_MIB USED_MIB AVAIL_MIB <<< $(free -m | awk '/^Mem:/ {print $2, $3, $7}')

# Geschiedenis (laatste 60 minuten) voor de grafiek in check_mem.sh
NOW_PCT=$(awk "BEGIN {printf \"%.1f\", ($USED_MIB / $TOTAL_MIB) * 100}")
echo "$NOW_PCT" >> "$HISTFILE"
tail -n 60 "$HISTFILE" > "${HISTFILE}.tmp" && mv "${HISTFILE}.tmp" "$HISTFILE"
chown ubuntu:ubuntu "$HISTFILE" 2>/dev/null || true

# Alert loggen als het totale gebruik onder de 20%-drempel zit
DREMPEL_MIB=$(awk "BEGIN {printf \"%.0f\", $TOTAL_MIB * ($DREMPEL_PCT / 100)}")
if [ "$USED_MIB" -lt "$DREMPEL_MIB" ]; then
    USED_GIB=$(awk "BEGIN {printf \"%.2f\", $USED_MIB / 1024}")
    DREMPEL_GIB=$(awk "BEGIN {printf \"%.2f\", $DREMPEL_MIB / 1024}")
    TOP_PROCES=$(ps -eo comm,%mem --sort=-%mem | awk 'NR==2 {print $1 " (" $2 "%)"}')
    log_to "$ALERT_LOG" "WAARSCHUWING: Geheugengebruik onder drempel (${USED_GIB} GiB / ${DREMPEL_GIB} GiB) | Zwaarste proces: $TOP_PROCES"
fi

# 2. Noodrem tegen OOM: als available onder 512 MiB zakt, direct ramdisk legen
if [ "$AVAIL_MIB" -lt "$MIN_AVAILABLE_MIB" ] && [ "$CURRENT_FILE_MIB" -gt 0 ]; then
    rm -f "$KEEPALIVE_FILE"
    log_to "$LOGFILE" "NOODREM: Available RAM laag (${AVAIL_MIB} MiB). Ramdisk geleegd (was ${CURRENT_FILE_MIB} MiB)."
    exit 0
fi

# Doelgeheugen bepalen op basis van config.conf (pct of mib)
if [ "$TARGET_TYPE" = "mib" ] && [ -n "$TARGET_VAL" ]; then
    TARGET_MIB="$TARGET_VAL"
else
    TARGET_PCT="${TARGET_VAL:-$TARGET_PCT}"
    TARGET_MIB=$(awk "BEGIN {printf \"%.0f\", $TOTAL_MIB * ($TARGET_PCT / 100)}")
fi

# Werkelijk verbruik zonder onze keepalive-file
OTHER_USED_MIB=$((USED_MIB - CURRENT_FILE_MIB))
[ "$OTHER_USED_MIB" -lt 0 ] && OTHER_USED_MIB=0

# Bereken benodigde grootte voor keepalive.bin
NEEDED_MIB=$((TARGET_MIB - OTHER_USED_MIB))
if [ "$NEEDED_MIB" -lt 0 ]; then
    NEEDED_MIB=0
elif [ "$NEEDED_MIB" -gt "$MAX_KEEPALIVE_MIB" ]; then
    NEEDED_MIB=$MAX_KEEPALIVE_MIB
fi

# Pas het bestand alleen aan als het verschil groter of gelijk is aan 50 MiB
DIFF=$((NEEDED_MIB - CURRENT_FILE_MIB))
ABS_DIFF=${DIFF#-}

if [ "$ABS_DIFF" -ge 50 ]; then
    if [ "$NEEDED_MIB" -eq 0 ]; then
        rm -f "$KEEPALIVE_FILE"
        log_to "$LOGFILE" "Ramdisk geleegd: ${CURRENT_FILE_MIB} MiB -> 0 MiB (eigen verbruik: ${OTHER_USED_MIB} MiB)"
    else
        truncate -s 0 "$KEEPALIVE_FILE"
        dd if=/dev/zero of="$KEEPALIVE_FILE" bs=1M count="$NEEDED_MIB" status=none
        log_to "$LOGFILE" "Ramdisk aangepast: ${CURRENT_FILE_MIB} MiB -> ${NEEDED_MIB} MiB (eigen verbruik: ${OTHER_USED_MIB} MiB, doel: ${TARGET_MIB} MiB)"
    fi
fi
