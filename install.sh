#!/bin/bash
set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT_PATH="$BASE_DIR/dynamic-ram-keepalive.sh"
CONFIG_FILE="$BASE_DIR/config.conf"
CRON_LINE="* * * * * $SCRIPT_PATH"

TARGET_INPUT="22%"

# Parse parameters
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --target|-t)
            TARGET_INPUT="$2"
            shift 2
            ;;
        --target=*)
            TARGET_INPUT="${1#*=}"
            shift
            ;;
        *)
            echo "Onbekende optie: $1"
            echo "Gebruik: $0 [--target <waarde>% | <waarde>MB]"
            exit 1
            ;;
    esac
done

TOTAL_MIB=$(free -m | awk '/^Mem:/ {print $2}')
TWENTY_PCT_MIB=$(awk "BEGIN {printf \"%.0f\", $TOTAL_MIB * 0.20}")

# Bereken doelwaarde in MiB en percentage
if [[ "$TARGET_INPUT" =~ ^([0-9]+(\.[0-9]+)?)%$ ]]; then
    TARGET_TYPE="pct"
    TARGET_VAL="${BASH_REMATCH[1]}"
    TARGET_MIB=$(awk "BEGIN {printf \"%.0f\", $TOTAL_MIB * ($TARGET_VAL / 100)}")
    TARGET_PCT="$TARGET_VAL"
elif [[ "$TARGET_INPUT" =~ ^([0-9]+)(MB|MiB|M|mb|m)?$ ]]; then
    TARGET_TYPE="mib"
    TARGET_VAL="${BASH_REMATCH[1]}"
    TARGET_MIB="$TARGET_VAL"
    TARGET_PCT=$(awk "BEGIN {printf \"%.1f\", ($TARGET_MIB / $TOTAL_MIB) * 100}")
else
    echo "Ongeldige --target waarde: '$TARGET_INPUT'. Gebruik bijv. 22% of 3000MB."
    exit 1
fi

echo "=== Oracle Keep-Alive Installatie ==="
echo "Ingesteld doel: ${TARGET_MIB} MiB (${TARGET_PCT}% van ${TOTAL_MIB} MiB totaal)"

# Waarschuwing als target onder 20% ligt
if [ "$TARGET_MIB" -lt "$TWENTY_PCT_MIB" ]; then
    echo -e "\033[33m[WAARSCHUWING] Je ingestelde doel (${TARGET_MIB} MiB / ${TARGET_PCT}%) ligt onder de 20%-drempel (${TWENTY_PCT_MIB} MiB)!\033[0m"
    echo -e "\033[33m               Oracle Cloud kan deze VM als inactief beschouwen en uitschakelen.\033[0m"
fi

# Config opslaan
cat << CFG > "$CONFIG_FILE"
TARGET_TYPE="$TARGET_TYPE"
TARGET_VAL="$TARGET_VAL"
TARGET_MIB="$TARGET_MIB"
CFG
echo "[OK] Configuratie opgeslagen in $CONFIG_FILE."

# 1. Rechten goedzetten
chmod +x "$BASE_DIR/dynamic-ram-keepalive.sh" "$BASE_DIR/check_mem.sh" "$BASE_DIR/verify.sh" "$BASE_DIR/install.sh" "$BASE_DIR/uninstall.sh" 2>/dev/null || true
echo "[OK] Uitvoerrechten ingesteld."

# 2. Root crontab bijwerken
TMP_CRON=$(mktemp)
sudo crontab -l 2>/dev/null | grep -v "dynamic-ram-keepalive.sh" | grep -v "^$" > "$TMP_CRON" || true
echo "$CRON_LINE" >> "$TMP_CRON"
sudo crontab "$TMP_CRON"
rm -f "$TMP_CRON"
echo "[OK] Cronjob toegevoegd aan root crontab."

# 3. Eerste run
sudo "$SCRIPT_PATH"
echo "[OK] Eerste run van dynamic-ram-keepalive.sh voltooid."

# 4. Direct verifiëren
echo ""
"$BASE_DIR/verify.sh"
