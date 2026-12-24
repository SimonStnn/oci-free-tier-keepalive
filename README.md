# Oracle Always Free RAM Keep-Alive

Houdt het fysieke RAM-gebruik dynamisch op **~22%** (~2.5–2.6 GiB van 11 GiB) zodat Oracle Cloud de VM niet als inactief beschouwt en uitschakelt (drempel: 20% over 7 dagen).

## Bestanden in deze map
- `dynamic-ram-keepalive.sh`: Draait elke minuut via de root crontab. Meet het echte RAM-verbruik en schaalt `/mnt/ramdisk/keepalive.bin` automatisch bij op een `ramfs`-mount (kan niet naar swap).
  - **`flock` lockfile:** Voorkomt dat twee cron-runs tegelijk draaien (`/var/run/dynamic-ram-keepalive.lock`).
  - **OOM-noodrem:** Leegt de ramdisk direct als `available` RAM onder de `512 MiB` zakt.
  - **Minimale stapgrootte:** Past het bestand alleen aan bij een verschil van `50 MiB` of meer (maximaal `2600 MiB`).
- `check_mem.sh`: Real-time dashboard met uptime, CPU-load, `free -h`, visuele RAM-balk, cronjob-status, ramdisk-grootte, top 3 processen en de laatste logregels/alerts.
- `keepalive.log`: Logt alleen daadwerkelijke aanpassingen aan de ramdisk. Begrensd op de laatste `200` regels.
- `memory_alerts.log`: Wordt alleen aangemaakt en getoond zodra `check_mem.sh` een meting onder de 20% vastlegt.

## Handige commando's
- Live dashboard openen:
  `watch -c -n 5 ~/oracle-keep-alive/check_mem.sh`
- Cronjob bekijken:
  `sudo crontab -l`
- Script handmatig uitvoeren:
  `sudo ~/oracle-keep-alive/dynamic-ram-keepalive.sh`
- Log live volgen:
  `tail -f ~/oracle-keep-alive/keepalive.log`
- Ramdisk uitschakelen en verwijderen:
  1. Verwijder de regel uit `sudo crontab -e`
  2. Voer uit: `sudo umount /mnt/ramdisk`

## Herstarts
De `ramfs`-mount verdwijnt bij een reboot, maar de cronjob herstelt hem automatisch binnen 1 minuut na het opstarten. De oude `ram-keepalive.service` staat uitgeschakeld.
