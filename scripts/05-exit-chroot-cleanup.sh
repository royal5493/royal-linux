#!/usr/bin/env bash
# ==============================================================================
# 05-exit-chroot-cleanup.sh — Safely Unmount Virtual Kernel Filesystems
# ==============================================================================
# Run this AFTER exiting chroot and BEFORE shutting down or taking a snapshot.
# Usage:
#   sudo bash scripts/05-exit-chroot-cleanup.sh                 # Unmount virtual FS only
#   sudo bash scripts/05-exit-chroot-cleanup.sh --unmount-root  # Also unmount /mnt/lfs
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run this script with sudo: sudo bash $0"
  exit 1
fi

LFS="${LFS:-/mnt/lfs}"
UNMOUNT_ROOT="${1:-}"

unmount_if_mounted() {
  local target="$1"
  if mountpoint -q "${target}" 2>/dev/null; then
    umount -v "${target}"
  else
    echo "[SKIP] ${target} is not mounted."
  fi
}

echo "=== Unmounting virtual kernel filesystems in reverse order ==="
unmount_if_mounted "${LFS}/dev/pts"
unmount_if_mounted "${LFS}/dev/shm"
unmount_if_mounted "${LFS}/run"
unmount_if_mounted "${LFS}/sys"
unmount_if_mounted "${LFS}/proc"
unmount_if_mounted "${LFS}/dev"

if [[ "${UNMOUNT_ROOT}" == "--unmount-root" ]]; then
  echo ""
  echo "=== Unmounting LFS root partition (${LFS}) ==="
  unmount_if_mounted "${LFS}"
fi

echo ""
echo "[OK] Cleanup complete. Safe to snapshot or power off the VM."
