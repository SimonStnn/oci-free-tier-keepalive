# Oracle Always Free RAM Keep-Alive

Houdt het fysieke RAM-gebruik dynamisch op **~22%** (~2.5–2.6 GiB van 11 GiB) zodat Oracle Cloud de VM niet als inactief beschouwt en uitschakelt (drempel: 20% over 7 dagen).

## Bestanden in deze repository
- `dynamic-ram-keepalive.sh`: Achtergrondscript dat elke minuut via de root crontab draait. Regelt het mounten van `ramfs`, schaalt `/mnt/ramdisk/keepalive.bin`, en schrijft naar alle logs:
  - **`flock` lockfile:** Voorkomt dubbele runs (`/var/run/dynamic-ram-keepalive.lock`).
  - **OOM-noodrem:** Leegt de ramdisk direct als `available` RAM onder de `512 MiB` zakt.
  - **Logging:** Logt wijzigingen in `keepalive.log`, dips onder 20% in `memory_alerts.log` (max 200 regels per log) en het laatste uur aan percentages in `mem_history.log` (60 metingen).
- `check_mem.sh`: Puur read-only live dashboard met uptime, CPU-load, `free -h`, visuele RAM-balk, cronjob-status, top 3 processen, recente logs/alerts en een 60-minuten sparkline-grafiek. Hoeft **niet** open te staan om het geheugenbeheer te laten werken.
- `install.sh`: Automatisch installatiescript (rechten, root crontab, opruimen oude systemd-service, eerste run en automatische verificatie via `verify.sh`).
- `verify.sh`: Controleert of alle scripts, cronjob, `ramfs`-mount en RAM-drempel correct werken.
- `uninstall.sh`: Verwijdert de cronjob, leegt en unmount `/mnt/ramdisk`, ruimt de lockfile op en vraagt optioneel of je de logs wilt verwijderen (gebruik `--keep-logs` om logs zonder vraag te behouden).
- `.gitignore`: Houdt gegenereerde `.log`- en `.lock`-bestanden buiten Git.

## Setup Guide (nieuwe installatie)
1. Clone de repository naar de home-map:
   ```bash
   git clone ssh://git@git.stijnen.be:3022/simon/oracle-vm-keep-alive.git ~/oracle-keep-alive
   cd ~/oracle-keep-alive
   ```
2. Draai het installatiescript (voert direct `verify.sh` uit):
   ```bash
   ./install.sh
   ```

## Huidige status nakijken
- **Snelle installatie- en statuscheck:**
  ```bash
  ~/oracle-keep-alive/verify.sh
  ```
- **Live dashboard (elke 5 seconden ververst):**
  ```bash
  watch -c -n 5 ~/oracle-keep-alive/check_mem.sh
  ```
- **Cronjob bekijken:**
  ```bash
  sudo crontab -l
  ```
- **Logs bekijken:**
  ```bash
  tail -f ~/oracle-keep-alive/keepalive.log
  cat ~/oracle-keep-alive/memory_alerts.log
  ```

## Uitschakelen en verwijderen
- **Standaard (vraagt of logs weg mogen):**
  ```bash
  ~/oracle-keep-alive/uninstall.sh
  ```
- **Logs direct behouden:**
  ```bash
  ~/oracle-keep-alive/uninstall.sh --keep-logs
  ```

## Herstarts
De `ramfs`-mount verdwijnt bij een reboot, maar de cronjob herstelt hem automatisch binnen 1 minuut na het opstarten.
