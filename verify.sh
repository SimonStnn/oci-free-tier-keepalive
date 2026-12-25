#!/bin/bash

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT_PATH="$BASE_DIR/dynamic-ram-keepalive.sh"
RAMDISK_DIR="/mnt/ramdisk"
DREMPEL_PCT=20
PASS=0
FAIL=0

check_ok()   { echo -e "\033[32m[PASS]\033[0m $1"; PASS=$((PASS+1)); }
check_fail() { echo -e "\033[31m[FAIL]\033[0m $1"; FAIL=$((FAIL+1)); }

echo "=== Oracle Keep-Alive Verificatie ==="

# 1. Scripts aanwezig en uitvoerbaar
for f in dynamic-ram-keepalive.sh check_mem.sh; do
    if [ -x "$BASE_DIR/$f" ]; then
        check_ok "$f aanwezig en uitvoerbaar"
    else
        check_fail "$f ontbreekt of is niet uitvoerbaar"
    fi
done

# 2. Root crontab
if sudo crontab -l 2>/dev/null | grep -qF "$SCRIPT_PATH"; then
    check_ok "Cronjob actief in root crontab"
else
    check_fail "Cronjob niet gevonden in root crontab"
fi

# 3. Oude systemd-service weg
if [ ! -f /etc/systemd/system/ram-keepalive.service ]; then
    check_ok "Oude ram-keepalive.service is niet meer aanwezig"
else
    check_fail "Oude ram-keepalive.service bestaat nog"
fi

# 4. ramfs mount
if mountpoint -q "$RAMDISK_DIR"; then
    FSTYPE=$(findmnt -n -o FSTYPE "$RAMDISK_DIR" 2>/dev/null)
    if [ "$FSTYPE" = "ramfs" ]; then
        check_ok "ramfs is correct gemount op $RAMDISK_DIR"
    else
        check_fail "$RAMDISK_DIR is gemount als '$FSTYPE' in plaats van 'ramfs'"
    fi
else
    check_fail "$RAMDISK_DIR is niet gemount (draai sudo $SCRIPT_PATH)"
fi

# 5. RAM-percentage >= 20%
read TOTAL_MIB USED_MIB <<< $(free -m | awk '/^Mem:/ {print $2, $3}')
PCT=$(awk "BEGIN {printf \"%.1f\", ($USED_MIB / $TOTAL_MIB) * 100}")
DREMPEL_MIB=$(awk "BEGIN {printf \"%.0f\", $TOTAL_MIB * ($DREMPEL_PCT / 100)}")
if [ "$USED_MIB" -ge "$DREMPEL_MIB" ]; then
    check_ok "RAM-gebruik is ${PCT}% (${USED_MIB}/${TOTAL_MIB} MiB >= ${DREMPEL_PCT}%)"
else
    check_fail "RAM-gebruik is ${PCT}% (${USED_MIB}/${TOTAL_MIB} MiB < ${DREMPEL_PCT}%)"
fi

echo ""
echo "Resultaat: $PASS geslaagd, $FAIL gefaald."
[ "$FAIL" -eq 0 ]
