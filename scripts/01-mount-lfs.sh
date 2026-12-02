#!/usr/bin/env bash
# ==============================================================================
# 01-mount-lfs.sh — Mount LFS Partition & Create Chapter 4 Directory Layout
# ==============================================================================
# LFS Book Reference: Chapters 2.6, 2.7, 3.1, and 4.2
# Run as: sudo bash scripts/01-mount-lfs.sh [ROOT_PART] [SWAP_PART]
# Example: sudo bash scripts/01-mount-lfs.sh /dev/sdb2 /dev/sdb1
#
# What this script does:
#   1. Mounts your dedicated LFS ext4 partition at /mnt/lfs
#   2. Activates the LFS swap partition (optional)
#   3. Creates $LFS/sources with sticky permissions (chmod a+wt)
#   4. Creates the Chapter 4 usr-merged directory layout & symlinks
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run this script with sudo: sudo bash $0 /dev/sdb2 /dev/sdb1"
  exit 1
fi

LFS="${LFS:-/mnt/lfs}"
ROOT_PART="${1:-/dev/sdb2}"
SWAP_PART="${2:-/dev/sdb1}"

# Safety check: never accidentally target the host root disk (/dev/sda)
if [[ "${ROOT_PART}" == /dev/sda* ]]; then
  echo "[ERROR] Refusing to target ${ROOT_PART} (looks like your Debian host disk!)."
  echo "        Pass your dedicated LFS disk partition, e.g.: /dev/sdb2"
  exit 1
fi

if [[ ! -b "${ROOT_PART}" ]]; then
  echo "[ERROR] Block device ${ROOT_PART} does not exist."
  echo "        Run 'lsblk' and partition your 50 GB LFS disk first (see docs/01-vmware-setup.md)."
  exit 1
fi

echo "=== [1/4] Mounting LFS root partition ${ROOT_PART} -> ${LFS} ==="
mkdir -pv "${LFS}"
if mountpoint -q "${LFS}"; then
  echo "[OK]  ${LFS} is already mounted."
else
  mount -v -t ext4 "${ROOT_PART}" "${LFS}"
fi

echo ""
echo "=== [2/4] Activating swap partition (${SWAP_PART}) ==="
if [[ -n "${SWAP_PART}" && -b "${SWAP_PART}" ]]; then
  if swapon --show=NAME --noheadings | grep -qx "${SWAP_PART}"; then
    echo "[OK]  Swap ${SWAP_PART} is already active."
  else
    swapon -v "${SWAP_PART}"
  fi
else
  echo "[INFO] Skipping swap (${SWAP_PART} not provided or not a block device)."
fi

echo ""
echo "=== [3/4] Creating ${LFS}/sources directory ==="
mkdir -pv "${LFS}/sources"
chmod -v a+wt "${LFS}/sources"

echo ""
echo "=== [4/4] Creating Chapter 4.2 Limited Directory Layout (usr-merged) ==="
mkdir -pv "${LFS}"/{etc,var} "${LFS}"/usr/{bin,lib,sbin}

# Create top-level symlinks: /bin -> usr/bin, /lib -> usr/lib, /sbin -> usr/sbin
for dir in bin lib sbin; do
  if [[ ! -L "${LFS}/${dir}" ]]; then
    ln -sv "usr/${dir}" "${LFS}/${dir}"
  else
    echo "[OK]  Symlink ${LFS}/${dir} -> $(readlink "${LFS}/${dir}") already exists."
  fi
done

# On x86_64, /lib64 holds the dynamic linker (ld-linux-x86-64.so.2)
case "$(uname -m)" in
  x86_64) mkdir -pv "${LFS}/lib64" ;;
esac

# Temporary cross-compiler directory (removed after Chapter 7)
mkdir -pv "${LFS}/tools"

echo ""
echo "=================================================================="
echo " SUCCESS: ${LFS} is mounted and initialized!"
echo " Current layout:"
ls -la "${LFS}"
echo ""
echo " Next step: sudo bash scripts/02-fetch-sources.sh"
echo "=================================================================="
