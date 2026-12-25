#!/bin/bash
set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT_PATH="$BASE_DIR/dynamic-ram-keepalive.sh"
CRON_LINE="* * * * * $SCRIPT_PATH"

echo "=== Oracle Keep-Alive Installatie ==="

# 1. Rechten goedzetten
chmod +x "$BASE_DIR/dynamic-ram-keepalive.sh" "$BASE_DIR/check_mem.sh" "$BASE_DIR/verify.sh" "$BASE_DIR/install.sh" "$BASE_DIR/uninstall.sh" 2>/dev/null || true
echo "[OK] Uitvoerrechten ingesteld."

# 2. Oude systemd-service opruimen indien aanwezig
if [ -f /etc/systemd/system/ram-keepalive.service ]; then
    sudo systemctl disable --now ram-keepalive.service 2>/dev/null || true
    sudo rm -f /etc/systemd/system/ram-keepalive.service
    sudo systemctl daemon-reload
    echo "[OK] Oude ram-keepalive.service verwijderd."
fi

# 3. Root crontab bijwerken (zonder dubbele regels, robuust via tempfile)
TMP_CRON=$(mktemp)
sudo crontab -l 2>/dev/null | grep -v "dynamic-ram-keepalive.sh" | grep -v "^$" > "$TMP_CRON" || true
echo "$CRON_LINE" >> "$TMP_CRON"
sudo crontab "$TMP_CRON"
rm -f "$TMP_CRON"
echo "[OK] Cronjob toegevoegd aan root crontab."

# 4. Script een eerste keer uitvoeren
sudo "$SCRIPT_PATH"
echo "[OK] Eerste run van dynamic-ram-keepalive.sh voltooid."

# 5. Direct verifiëren
echo ""
"$BASE_DIR/verify.sh"
