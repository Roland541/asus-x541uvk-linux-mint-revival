#!/usr/bin/env bash
set -euo pipefail

[[ "${EUID}" -eq 0 ]] || { echo "Run with sudo: sudo bash $0 [--with-tlp]"; exit 1; }

WITH_TLP="${1:-}"
PACKAGES=(zram-tools intel-media-va-driver vainfo lm-sensors s-tui stress smartmontools p7zip-full unrar ufw)
[[ "${WITH_TLP}" == "--with-tlp" ]] && PACKAGES+=(tlp tlp-rdw)

echo "[1/5] Installing packages..."
apt-get update -y && apt-get install -y "${PACKAGES[@]}"

echo "[2/5] Configuring zram (zstd, 50% RAM)..."
printf "ALGO=zstd\nPERCENT=50\nPRIORITY=100\n" > /etc/default/zramswap
systemctl enable --now zramswap && systemctl restart zramswap

echo "[3/5] Applying sysctl memory parameters..."
printf "vm.swappiness=100\nvm.page-cluster=0\nvm.vfs_cache_pressure=50\n" > /etc/sysctl.d/99-zram-optimize.conf
sysctl --system > /dev/null

echo "[4/5] Checking GRUB for pci=noaer..."
if ! grep -q "pci=noaer" /etc/default/grub; then
  cp /etc/default/grub "/etc/default/grub.bak.$(date +%s)"
  sed -i 's/^\(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*\)"/\1 pci=noaer"/' /etc/default/grub
  update-grub
fi

echo "[5/5] Enabling UFW & optional services..."
ufw default deny incoming && ufw default allow outgoing && ufw --force enable
[[ "${WITH_TLP}" == "--with-tlp" ]] && systemctl enable --now tlp

echo "Done! Reboot if GRUB changed, apply Firefox about:config tweaks, and create a Timeshift snapshot."
