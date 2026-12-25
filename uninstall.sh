#!/bin/bash
set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
RAMDISK_DIR="/mnt/ramdisk"
LOCKFILE="/var/run/dynamic-ram-keepalive.lock"
KEEP_LOGS=false

# Flag controleren om logs direct te behouden zonder vraag
if [[ "$1" == "--keep-logs" ]]; then
    KEEP_LOGS=true
fi

echo "=== Oracle Keep-Alive Deïnstallatie ==="

# 1. Cronjob verwijderen uit root crontab
EXISTING_CRON=$(sudo crontab -l 2>/dev/null || true)
if echo "$EXISTING_CRON" | grep -qF "dynamic-ram-keepalive.sh"; then
    (echo "$EXISTING_CRON" | grep -v "dynamic-ram-keepalive.sh") | sudo crontab - || true
    echo "[OK] Cronjob verwijderd uit root crontab."
else
    echo "[OK] Geen cronjob gevonden in root crontab."
fi

# 2. Ramdisk legen en unmounten
if mountpoint -q "$RAMDISK_DIR"; then
    sudo rm -f "$RAMDISK_DIR/keepalive.bin"
    sudo umount "$RAMDISK_DIR"
    echo "[OK] $RAMDISK_DIR geleegd en ge-unmount."
else
    echo "[OK] $RAMDISK_DIR was niet gemount."
fi

if [ -d "$RAMDISK_DIR" ]; then
    sudo rmdir "$RAMDISK_DIR" 2>/dev/null && echo "[OK] Lege map $RAMDISK_DIR verwijderd." || true
fi

# 3. Lockfile opruimen
if [ -f "$LOCKFILE" ]; then
    sudo rm -f "$LOCKFILE"
    echo "[OK] Lockfile $LOCKFILE verwijderd."
fi

# 4. Logbestanden verwijderen of behouden
if [ "$KEEP_LOGS" = true ]; then
    echo "[OK] Logbestanden behouden (--keep-logs)."
else
    read -p "Wil je de logbestanden (keepalive.log, memory_alerts.log, mem_history.log) verwijderen? [j/N] " REPLY
    if [[ "$REPLY" =~ ^[JjYy]$ ]]; then
        rm -f "$BASE_DIR/keepalive.log" "$BASE_DIR/memory_alerts.log" "$BASE_DIR/mem_history.log"
        echo "[OK] Logbestanden verwijderd."
    else
        echo "[OK] Logbestanden behouden."
    fi
fi

echo ""
echo "Deïnstallatie voltooid."
