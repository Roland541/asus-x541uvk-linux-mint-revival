# Reviving an Old 4 GB RAM Laptop with Linux Mint 22.3 Xfce (ASUS X541UVK)

A complete step-by-step guide, hardware diagnostic log, and optimization blueprint for turning an aging, low-spec 2017 laptop into a fast, cool, and reliable daily driver using **Linux Mint 22.3 (Xfce)**.

---

## 1. Hardware Specifications & Initial State
- **Laptop:** ASUS X541UVK (2017)
- **CPU:** Intel Core i5-7200U (2C/4T, up to 3.1 GHz, Intel HD Graphics 620)
- **Dedicated GPU:** NVIDIA GeForce 920MX (Maxwell, 2 GB VRAM)
- **RAM:** 4 GB DDR4-2400 soldered (running at 2133 MT/s)
- **Storage:** Kingston <SSD_MODEL> (240 GB SATA SSD) — `<SSD_DEVICE>` (e.g., `<STORAGE_DEV>`)
- **Wi-Fi Card:** Realtek RTL8723BE (PCIe `<PCIE_BUS_ID>`, e.g., `<PCIE_BUS>`)
- **Optical Drive:** <OPTICAL_DRIVE> (DVD±RW)

---

## 2. Phase 1: Physical Inspection & Hardware Health Testing
Before tuning the OS, every hardware component was stress-tested and verified on Linux:

- **Cleaning & BIOS Prep:** Opened chassis for dust cleaning and disabled **Secure Boot** in BIOS so third-party DKMS kernel modules (NVIDIA) load cleanly.
- **CPU & Thermal Health (`lm-sensors` + `s-tui` + `stress`):**
  - Idle temperatures: **31°C – 34°C** (fan at `0 RPM`).
  - Sustained 100% all-core stress test: Stabilized at **82°C – 85°C** while holding **3100 MHz** max turbo across all threads with **0 MCE hardware errors** and **0 thermal throttling events**.
- **SSD Health (`smartmontools`):**
  - `sudo smartctl -a <SSD_DEVICE>` -> **PASSED** (`87%` SSD life left, `0` reallocated sectors, `0` SATA CRC errors).
- **Battery Health (`upower`):**
  - `upower -i <BATTERY_DEVICE>` -> Retained **73.6% capacity** (`25.43 Wh` / `34.56 Wh` design) after 1,640 cycles, with **~7.25 W** idle system draw (~3 hours light unplugged runtime).

---

## 3. Phase 2: OS Installation & Critical Hardware Fixes

### A. Stopping the `pcieport AER` Log Flood (`rtl8723be`)
The Realtek `rtl8723be` PCIe Wi-Fi card triggered massive PCIe Advanced Error Reporting (`AER`) spam in `/var/log/syslog` and `kern.log`, consuming ~178 GB of SSD space.
- **Fix:** Added `pci=noaer` to `GRUB_CMDLINE_LINUX_DEFAULT` in `/etc/default/grub`:
  ```bash
  sudo sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash pci=noaer"/' /etc/default/grub
  sudo update-grub
  ```
- Cleared bloated `/var/log` files, restoring **~191 GB** of free space.

### B. Legacy NVIDIA 920MX (`nvidia-driver-470`) & Kernel Pinning
The Maxwell-based GeForce 920MX requires legacy **`nvidia-driver-470`**, which does not compile against HWE kernels `6.14+`.
- **Fix:** Purged HWE kernels (`6.14` / `7.0` and `linux-generic-hwe-24.04`) and pinned the system to **LTS `6.8.0-151-generic`** (`linux-image-generic` + `linux-headers-generic`).
- Configured **NVIDIA PRIME** in **`on-demand`** mode (`sudo prime-select on-demand`), keeping the 920MX asleep (`0 W`) during normal desktop use while allowing GPU offloading when needed:
  ```bash
  __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia <APPLICATION_COMMAND>
  ```

---

## 4. Phase 3: Performance & 4 GB RAM Optimization

### A. Compressed RAM Swap (`zram`) + `sysctl` Memory Tuning
To keep 4 GB of RAM responsive and protect the DRAM-less Kingston SSD from heavy swap writes:
```bash
sudo apt install -y zram-tools
echo -e "ALGO=zstd\nPERCENT=50\nPRIORITY=100" | sudo tee /etc/default/zramswap
sudo systemctl restart zramswap

cat << 'SYSCTL' | sudo tee /etc/sysctl.d/99-zram-optimize.conf
vm.swappiness=100
vm.page-cluster=0
vm.vfs_cache_pressure=50
SYSCTL
sudo sysctl --system
```

### B. Intel HD 620 Hardware Video Acceleration (`VA-API`)
Installed Intel's media driver so 1080p H.264/VP9 video decodes on the integrated GPU's dedicated media engine (~1–2 W) instead of maxing out the CPU:
```bash
sudo apt install -y intel-media-va-driver vainfo
```

### C. Firefox Low-RAM & Hardware Decoding Profile (`about:config`)
- `dom.ipc.processCount` = `2` (limits content processes on 4 GB RAM)
- `browser.tabs.unloadOnLowMemory` = `true`
- `browser.sessionhistory.max_total_viewers` = `1`
- `browser.cache.disk.enable` = `false` (eliminates SSD cache writes)
- `browser.cache.memory.enable` = `true` & `browser.cache.memory.capacity` = `65536` (64 MB RAM cap)
- `browser.sessionstore.interval` = `60000`
- `media.ffmpeg.vaapi.enabled` = `true` & `media.rdd-ffmpeg.enabled` = `true`
- `media.av1.enabled` = `false` (forces YouTube/sites to serve VP9/H.264, which 7th-gen Intel HD 620 decodes in hardware)
- Installed **uBlock Origin** to cut per-tab RAM usage by ~30–40%.

---

## 5. Phase 4: Backup, Security & Essential Utilities
- **Firewall:** Enabled `ufw` (`Incoming: Deny`, `Outgoing: Allow`).
- **System Snapshots:** Configured **Timeshift** (excluding `/home/<YOUR_USERNAME>` and `/root`) with clean baseline and post-optimization checkpoints.
- **Optical Drive & Archives:** Installed `libdvd-pkg` (`libdvdcss2`), `p7zip-full`, `unrar`, `smartmontools`, `s-tui`, and `stress`.

---

## 6. Quick Setup
```bash
git clone https://github.com/<GITHUB_USER>/asus-x541uvk-linux-mint-revival.git
cd asus-x541uvk-linux-mint-revival
sudo bash optimize.sh
```
