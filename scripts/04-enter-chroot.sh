#!/usr/bin/env bash
# ==============================================================================
# 04-enter-chroot.sh — Mount Virtual Kernel Filesystems & Enter LFS Chroot
# ==============================================================================
# LFS Book Reference: Chapters 7.2, 7.3, and 7.4
# Run as: sudo bash scripts/04-enter-chroot.sh
#
# Safe to re-run anytime (e.g., after rebooting your VM to resume Chapter 8)!
# Checks 'mountpoint -q' before mounting so filesystems are never double-mounted.
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run this script with sudo: sudo bash $0"
  exit 1
fi

LFS="${LFS:-/mnt/lfs}"

if ! mountpoint -q "${LFS}"; then
  echo "[ERROR] ${LFS} is not mounted!"
  echo "        Mount it first: sudo bash scripts/01-mount-lfs.sh /dev/sdb2 /dev/sdb1"
  exit 1
fi

echo "=== [1/3] Setting root ownership on ${LFS} (Chapter 7.2) ==="
chown --from lfs -R root:root "${LFS}"/{usr,var,etc,tools} 2>/dev/null || \
  chown -R root:root "${LFS}"/{usr,var,etc,tools}
case "$(uname -m)" in
  x86_64) chown --from lfs -R root:root "${LFS}/lib64" 2>/dev/null || chown -R root:root "${LFS}/lib64" ;;
esac

echo "=== [2/3] Mounting Virtual Kernel File Systems (Chapter 7.3) ==="
mkdir -pv "${LFS}"/{dev,proc,sys,run}

if ! mountpoint -q "${LFS}/dev"; then
  mount -v --bind /dev "${LFS}/dev"
fi

if ! mountpoint -q "${LFS}/dev/pts"; then
  mount -vt devpts devpts -o gid=5,mode=0620 "${LFS}/dev/pts"
fi

if ! mountpoint -q "${LFS}/proc"; then
  mount -vt proc proc "${LFS}/proc"
fi

if ! mountpoint -q "${LFS}/sys"; then
  mount -vt sysfs sysfs "${LFS}/sys"
fi

if ! mountpoint -q "${LFS}/run"; then
  mount -vt tmpfs tmpfs "${LFS}/run"
fi

if [[ -h "${LFS}/dev/shm" ]]; then
  install -v -d -m 1777 "${LFS}$(realpath -m /dev/shm)"
elif ! mountpoint -q "${LFS}/dev/shm"; then
  mount -vt tmpfs -o nosuid,nodev tmpfs "${LFS}/dev/shm"
fi

echo "=== [3/3] Entering LFS chroot environment (Chapter 7.4) ==="
if [[ $# -gt 0 ]]; then
  echo "[INFO] Running command inside chroot: $*"
  chroot "${LFS}" /usr/bin/env -i \
    HOME=/root \
    TERM="${TERM:-xterm-256color}" \
    PS1='(lfs chroot) \u:\w\$ ' \
    PATH=/usr/bin:/usr/sbin \
    MAKEFLAGS="-j$(nproc)" \
    TESTSUITEFLAGS="-j$(nproc)" \
    /bin/bash --login -c "$*"
else
  echo "[INFO] Inside chroot, '/' IS your new LFS system. Type 'exit' to leave."
  echo ""
  chroot "${LFS}" /usr/bin/env -i \
    HOME=/root \
    TERM="${TERM:-xterm-256color}" \
    PS1='(lfs chroot) \u:\w\$ ' \
    PATH=/usr/bin:/usr/sbin \
    MAKEFLAGS="-j$(nproc)" \
    TESTSUITEFLAGS="-j$(nproc)" \
    /bin/bash --login
fi
