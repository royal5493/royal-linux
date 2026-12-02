#!/usr/bin/env bash
# ==============================================================================
# 03-setup-lfs-user.sh — Create Isolated 'lfs' Build User & Clean Environment
# ==============================================================================
# LFS Book Reference: Chapters 4.3 & 4.4 (Adding the LFS User & Environment)
# Run as: sudo bash scripts/03-setup-lfs-user.sh
#
# Why a dedicated 'lfs' user?
#   Building Chapters 5 & 6 as 'root' risks accidentally overwriting your Debian
#   host system if a typo occurs in a build command. The 'lfs' user only has
#   write access inside $LFS, keeping your host OS completely safe.
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run this script with sudo: sudo bash $0"
  exit 1
fi

LFS="${LFS:-/mnt/lfs}"

if ! mountpoint -q "${LFS}"; then
  echo "[ERROR] ${LFS} is not mounted! Run: sudo bash scripts/01-mount-lfs.sh /dev/sdb2"
  exit 1
fi

echo "=== [1/4] Creating 'lfs' group and user ==="
if ! getent group lfs >/dev/null; then
  groupadd lfs
  echo "[OK]  Created group 'lfs'."
else
  echo "[OK]  Group 'lfs' already exists."
fi

if ! id -u lfs >/dev/null 2>&1; then
  useradd -s /bin/bash -g lfs -m -k /dev/null lfs
  echo "[OK]  Created user 'lfs'."
  if [[ -t 0 ]]; then
    echo "[INFO] Setting password for 'lfs' user (you can choose something simple like 'lfs'):"
    passwd lfs
  else
    echo "[INFO] Non-interactive session detected; skipping 'passwd lfs' (use 'sudo su - lfs' or set a password later)."
  fi
else
  echo "[OK]  User 'lfs' already exists."
fi

echo ""
echo "=== [2/4] Granting 'lfs' ownership of ${LFS} build directories ==="
chown -v lfs "${LFS}"/{usr{,/*},var,etc,tools}
case "$(uname -m)" in
  x86_64) chown -v lfs "${LFS}/lib64" ;;
esac

echo ""
echo "=== [3/4] Writing clean ~/.bash_profile and ~/.bashrc for 'lfs' ==="
# .bash_profile clears ALL host environment variables using 'env -i'
cat > /home/lfs/.bash_profile << 'EOF'
exec env -i HOME=$HOME TERM=$TERM PS1='\u:\w\$ ' /bin/bash
EOF

# .bashrc configures the exact LFS cross-compilation environment
cat > /home/lfs/.bashrc << 'EOF'
set +h
umask 022
LFS=/mnt/lfs
LC_ALL=POSIX
LFS_TGT=$(uname -m)-lfs-linux-gnu
PATH=/usr/bin
if [ ! -L /bin ]; then PATH=/bin:$PATH; fi
PATH=$LFS/tools/bin:$PATH
CONFIG_SITE=$LFS/usr/share/config.site
MAKEFLAGS="-j$(nproc)"
export LFS LC_ALL LFS_TGT PATH CONFIG_SITE MAKEFLAGS
EOF

chown -v lfs:lfs /home/lfs/.bash_profile /home/lfs/.bashrc

echo ""
echo "=== [4/4] Checking /etc/bash.bashrc (LFS Chapter 4.4 precaution) ==="
if [[ -f /etc/bash.bashrc ]]; then
  echo "[INFO] Moving host /etc/bash.bashrc -> /etc/bash.bashrc.NOUSE (prevents host env leakage)."
  echo "       You can restore it after finishing LFS."
  mv -v /etc/bash.bashrc /etc/bash.bashrc.NOUSE
else
  echo "[OK]  /etc/bash.bashrc not present (or already moved)."
fi

echo ""
echo "=================================================================="
echo " SUCCESS: Isolated 'lfs' user environment is ready!"
echo ""
echo " Take a VMware Snapshot NOW named: 01-clean-host-ready"
echo ""
echo " Then switch to the 'lfs' user and begin Chapter 5:"
echo "   su - lfs"
echo "   env | sort   # Verify LFS, LFS_TGT, MAKEFLAGS, PATH"
echo "=================================================================="
