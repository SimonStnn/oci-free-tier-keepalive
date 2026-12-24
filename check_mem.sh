#!/bin/bash

# Configuratie
DREMPEL_PERCENTAGE=20
RAMDISK_PAD="/mnt/ramdisk"
SCRIPT_PAD="/home/ubuntu/oracle-keep-alive/dynamic-ram-keepalive.sh"
LOGBESTAND="$HOME/oracle-keep-alive/memory_alerts.log"
KEEPALIVE_LOG="$HOME/oracle-keep-alive/keepalive.log"
AANTAL_LOGREGELS=5
AANTAL_ALERTS=3

# Kleurcodes
GROEN="\033[32m"
ROOD="\033[31m"
GEEL="\033[33m"
CYAAN="\033[36m"
RESET="\033[0m"

# 1. Systeem-uptime en CPU-load
UPTIME_STR=$(uptime -p 2>/dev/null | sed 's/^up //')
LOAD_STR=$(awk '{print $1 ", " $2 ", " $3}' /proc/loadavg)
echo -e "${CYAAN}Uptime:${RESET} ${UPTIME_STR}  |  ${CYAAN}Load:${RESET} ${LOAD_STR}\n"

# 2. Standaard geheugentabel
free -h
echo ""

# 3. Controleer of de root crontab actief is
if sudo -n crontab -l 2>/dev/null | grep -q "$SCRIPT_PAD"; then
    CRON_TEKST="${GROEN}ACTIEF${RESET} (root crontab)"
elif crontab -l 2>/dev/null | grep -q "$SCRIPT_PAD"; then
    CRON_TEKST="${GROEN}ACTIEF${RESET} (user crontab)"
else
    CRON_TEKST="${GEEL}ONBEKEND / NIET GEVONDEN${RESET}"
fi

# Bereken hoeveel MiB er in /mnt/ramdisk staat
if mountpoint -q "$RAMDISK_PAD"; then
    RAMDISK_MIB=$(du -sm "$RAMDISK_PAD" 2>/dev/null | awk '{print $1}')
else
    RAMDISK_MIB=0
fi

# 4. Haal totaal en gebruikt geheugen op in MiB
read TOTAAL_MIB GEBRUIKT_MIB <<< $(free -m | awk '/^Mem:/ {print $2, $3}')
WERKELIJK_GEBRUIKT_MIB=$GEBRUIKT_MIB

# Bereken de drempel en waarden in MiB en GiB
DREMPEL_MIB=$(awk "BEGIN {printf \"%.0f\", $TOTAAL_MIB * ($DREMPEL_PERCENTAGE / 100)}")
DREMPEL_GIB=$(awk "BEGIN {printf \"%.2f\", $DREMPEL_MIB / 1024}")
WERKELIJK_GIB=$(awk "BEGIN {printf \"%.2f\", $WERKELIJK_GEBRUIKT_MIB / 1024}")
RAMDISK_GIB=$(awk "BEGIN {printf \"%.2f\", $RAMDISK_MIB / 1024}")
PCT=$(awk "BEGIN {printf \"%.1f\", ($WERKELIJK_GEBRUIKT_MIB / $TOTAAL_MIB) * 100}")
PCT_INT=$(awk "BEGIN {printf \"%.0f\", ($WERKELIJK_GEBRUIKT_MIB / $TOTAAL_MIB) * 100}")

# Kleurbalk (20 blokjes breed)
BREEDTE=20
GEVULD=$(( (PCT_INT * BREEDTE) / 100 ))
[ "$GEVULD" -gt "$BREEDTE" ] && GEVULD=$BREEDTE
[ "$GEVULD" -lt 0 ] && GEVULD=0
LEEG=$(( BREEDTE - GEVULD ))

BALK_KLEUR="$GROEN"
[ "$WERKELIJK_GEBRUIKT_MIB" -lt "$DREMPEL_MIB" ] && BALK_KLEUR="$ROOD"

BALK_GEVULD=$(printf '█%.0s' $(seq 1 "$GEVULD" 2>/dev/null))
BALK_LEEG=$(printf '░%.0s' $(seq 1 "$LEEG" 2>/dev/null))
[ "$GEVULD" -eq 0 ] && BALK_GEVULD=""
[ "$LEEG" -eq 0 ] && BALK_LEEG=""

# 5. Overzicht printen
echo -e "RAM-gebruik        : [${BALK_KLEUR}${BALK_GEVULD}${RESET}${BALK_LEEG}] ${BALK_KLEUR}${PCT}%${RESET}"
echo -e "Cronjob status     : $CRON_TEKST"
echo -e "Ramdisk verbruik   : ${CYAAN}${RAMDISK_GIB} GiB${RESET} (${RAMDISK_MIB} MiB op $RAMDISK_PAD)"
echo -e "Memory ${DREMPEL_PERCENTAGE}%-drempel : ${GEEL}~${DREMPEL_GIB} GiB${RESET} (${DREMPEL_MIB} MiB)"

if [ "$WERKELIJK_GEBRUIKT_MIB" -ge "$DREMPEL_MIB" ]; then
    echo -e "Status             : ${GROEN}GOED${RESET} (${WERKELIJK_GIB} GiB / ${WERKELIJK_GEBRUIKT_MIB} MiB totaal in gebruik)"
else
    echo -e "Status             : ${ROOD}SLECHT${RESET} (${WERKELIJK_GIB} GiB / ${WERKELIJK_GEBRUIKT_MIB} MiB totaal in gebruik - onder ${DREMPEL_PERCENTAGE}%!)"
    TIJDSTIP=$(date "+%Y-%m-%d %H:%M:%S")
    TOP_PROCES=$(ps -eo comm,%mem --sort=-%mem | awk 'NR==2 {print $1 " (" $2 "%)"}')
    echo "[$TIJDSTIP] WAARSCHUWING: Geheugengebruik onder drempel (${WERKELIJK_GIB} GiB / ${DREMPEL_GIB} GiB) | Zwaarste proces: $TOP_PROCES" >> "$LOGBESTAND"
fi

# 6. Top 3 processen
echo -e "\n${CYAAN}Top 3 geheugenverbruikers:${RESET}"
ps -eo pid,comm,%mem,rss --sort=-%mem | head -n 4 | awk '
NR==1 {printf "%-8s %-20s %-8s %s\n", $1, $2, $3, "RAM (MiB)"}
NR>1  {printf "%-8s %-20s %-8s %.1f\n", $1, $2, $3"%", $4/1024}'

# 7. Laatste aanpassingen uit keepalive.log
echo -e "\n${CYAAN}Laatste $AANTAL_LOGREGELS aanpassingen (keepalive.log):${RESET}"
if [ -f "$KEEPALIVE_LOG" ] && [ -s "$KEEPALIVE_LOG" ]; then
    tail -n "$AANTAL_LOGREGELS" "$KEEPALIVE_LOG"
else
    echo "(Nog geen aanpassingen gelogd)"
fi

# 8. Laatste alerts uit memory_alerts.log (alleen als er alerts zijn)
if [ -f "$LOGBESTAND" ] && [ -s "$LOGBESTAND" ]; then
    echo -e "\n${ROOD}Laatste $AANTAL_ALERTS alerts (memory_alerts.log):${RESET}"
    tail -n "$AANTAL_ALERTS" "$LOGBESTAND"
fi

# 9. Sparkline-grafiek van globale memory usage (laatste 60 min)
HISTFILE="$HOME/oracle-keep-alive/mem_history.log"
echo -e "\n${CYAAN}RAM-verloop (laatste 60 min, schaal 0-100%):${RESET}"
if [ -f "$HISTFILE" ] && [ -s "$HISTFILE" ]; then
    awk -v g="$GROEN" -v r="$ROOD" -v d="$DREMPEL_PERCENTAGE" -v rst="$RESET" '
    BEGIN {
        split("▁ ▂ ▃ ▄ ▅ ▆ ▇ █", bars, " ")
        min=100; max=0; n=0
    }
    {
        val=$1+0
        vals[++n]=val
        if (val<min) min=val
        if (val>max) max=val
    }
    END {
        printf "["
        for (i=1; i<=n; i++) {
            idx = int((vals[i] / 100) * 7) + 1
            if (idx < 1) idx = 1
            if (idx > 8) idx = 8
            col = (vals[i] >= d) ? g : r
            printf "%s%s%s", col, bars[idx], rst
        }
        printf "]  min: %.1f%% | max: %.1f%% | (%d metingen)\n", min, max, n
    }' "$HISTFILE"
else
    echo "(Nog geen data — wacht 1 minuut op de eerste cron-run)"
fi
