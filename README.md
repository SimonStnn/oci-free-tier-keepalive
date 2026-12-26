# OCI Free Tier Keep-Alive

![Platform](https://img.shields.io/badge/platform-Linux-lightgrey?logo=linux&logoColor=white)
![Oracle Cloud](https://img.shields.io/badge/Oracle_Cloud-Always_Free-F80000?logo=oracle&logoColor=white)
![Shell](https://img.shields.io/badge/language-Bash-4EAA25?logo=gnubash&logoColor=white)
![Target RAM](https://img.shields.io/badge/RAM_target-~22%25-blue)

A lightweight, automated `ramfs` keep-alive script and read-only terminal dashboard for **Oracle Cloud Always Free** VMs.

## The Problem
Oracle Cloud Infrastructure (OCI) automatically reclaims "idle" Always Free compute instances if, over a 7-day period, the 95th percentile of CPU, network, **and** memory utilization all remain below **20%**. For lightweight home-lab or dev servers that sit mostly idle, this can lead to unexpected shutdowns and lost uptime.

## How This Solves It
Instead of running heavy background workloads or wasting CPU cycles, this tool keeps physical RAM utilization steadily around your configured target (default **22%**) using a dynamic `ramfs` mount (`/mnt/ramdisk`):

- **Non-swappable memory:** Uses `ramfs` (not `tmpfs`), so allocated memory always counts toward physical RAM usage and never spills into swap.
- **Dynamic scaling:** Measures real memory usage every minute via cron and sizes `/mnt/ramdisk/keepalive.bin` only by what is needed to reach your target. It only writes when the difference is `>= 50 MiB`.
- **OOM safeguard:** Immediately clears the ramdisk if available system memory drops below `512 MiB`.
- **Concurrency protection:** Uses `flock` (`/var/run/dynamic-ram-keepalive.lock`) so overlapping cron runs never collide.
- **Lightweight logging:** Logs adjustments to `keepalive.log`, dips below 20% to `memory_alerts.log` (capped at 200 lines each), and the last 60 minutes of usage to `mem_history.log`.

## Quick Start (Installation)

1. Clone the repository:
   ```bash
   git clone [https://github.com/SimonStnn/oci-free-tier-keepalive.git](https://github.com/SimonStnn/oci-free-tier-keepalive.git) ~/oracle-keep-alive
   cd ~/oracle-keep-alive
   ```
2. Run the installer (this also runs `verify.sh` at the end):
   ```bash
   # Default target (22%)
   ./install.sh

   # Custom target in percentage
   ./install.sh --target 25%

   # Custom target in megabytes
   ./install.sh --target 3000MB
   ```
   > **Note:** Setting a target below **20%** triggers a warning during installation, as Oracle Cloud may still consider the VM idle.

## Monitoring & Status Checks

- **Verify installation and threshold:**
  ```bash
  ~/oracle-keep-alive/verify.sh
  ```
- **Open the live dashboard (refreshes every 5 seconds):**
  ```bash
  watch -c -n 5 ~/oracle-keep-alive/check_mem.sh
  ```
- **Inspect the cron job:**
  ```bash
  sudo crontab -l
  ```
- **View logs:**
  ```bash
  tail -f ~/oracle-keep-alive/keepalive.log
  cat ~/oracle-keep-alive/memory_alerts.log
  ```

## Uninstalling

- **Standard uninstall (prompts before deleting logs):**
  ```bash
  ~/oracle-keep-alive/uninstall.sh
  ```
- **Keep existing logs without prompting:**
  ```bash
  ~/oracle-keep-alive/uninstall.sh --keep-logs
  ```

## Reboot Behavior
The `ramfs` mount is cleared on reboot, which is expected. The root cron job automatically remounts `/mnt/ramdisk` and restores memory usage within 1 minute after startup.
