#!/usr/bin/env bash
# ==============================================================================
# 02-fetch-sources.sh — Download & Verify All LFS 13.1-systemd Source Packages
# ==============================================================================
# LFS Book Reference: Chapter 3.1 (Packages and Patches)
# Run as: sudo bash scripts/02-fetch-sources.sh
#
# What this script does:
#   1. Fetches the official LFS 13.1-systemd wget-list-systemd and md5sums
#   2. Downloads all ~90 upstream tarballs & patches into $LFS/sources
#   3. Verifies every file against md5sums so corrupted downloads fail early
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run this script with sudo: sudo bash $0"
  exit 1
fi

LFS="${LFS:-/mnt/lfs}"
LFS_VERSION="13.1-systemd"
BASE_URL="https://www.linuxfromscratch.org/lfs/downloads/${LFS_VERSION}"
SRC_DIR="${LFS}/sources"

if ! mountpoint -q "${LFS}"; then
  echo "[ERROR] ${LFS} is not mounted! Run: sudo bash scripts/01-mount-lfs.sh /dev/sdb2"
  exit 1
fi

mkdir -pv "${SRC_DIR}"
chmod -v a+wt "${SRC_DIR}"

echo "=== [1/3] Downloading official LFS ${LFS_VERSION} package manifests ==="
wget -q --show-progress -O "${SRC_DIR}/wget-list-systemd" "${BASE_URL}/wget-list-systemd"
wget -q --show-progress -O "${SRC_DIR}/md5sums"           "${BASE_URL}/md5sums"

echo ""
echo "=== [2/3] Downloading all source tarballs & patches (resume-safe) ==="
echo "[INFO] This downloads ~600-800 MB. If interrupted, simply re-run this script."
wget --input-file="${SRC_DIR}/wget-list-systemd" \
     --continue \
     --tries=3 \
     --timeout=30 \
     --directory-prefix="${SRC_DIR}"

echo ""
echo "=== [3/3] Verifying MD5 checksums of all downloaded files ==="
pushd "${SRC_DIR}" >/dev/null
if md5sum -c md5sums; then
  echo ""
  echo "[OK] All package checksums verified!"
else
  echo ""
  echo "[ERROR] One or more files failed MD5 verification!"
  echo "        Delete any FAILED file in ${SRC_DIR} and re-run this script."
  popd >/dev/null
  exit 1
fi
popd >/dev/null

# Ensure root owns all source files (recommended by LFS Chapter 3.1)
chown root:root "${SRC_DIR}"/*

echo ""
echo "=================================================================="
echo " SUCCESS: All LFS ${LFS_VERSION} sources are downloaded & verified!"
echo " Next step: sudo bash scripts/03-setup-lfs-user.sh"
echo "=================================================================="
