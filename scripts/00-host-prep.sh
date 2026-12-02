#!/usr/bin/env bash
# ==============================================================================
# 00-host-prep.sh — Prepare Debian/Ubuntu VM Host & Verify LFS 13.1 Prerequisites
# ==============================================================================
# LFS Book Reference: Chapter 2.2 (Host System Requirements)
# Run as: sudo bash scripts/00-host-prep.sh
#
# What this script does:
#   1. Installs required build tools on Debian/Ubuntu (gcc, g++, bison, gawk, etc.)
#   2. Ensures /bin/sh points to bash (Debian defaults to dash, which breaks LFS!)
#   3. Runs a full LFS 13.1 minimum-version check and g++ compilation test
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run this script with sudo: sudo bash $0"
  exit 1
fi

echo "=== [1/3] Installing required host development packages ==="
if command -v apt-get >/dev/null 2>&1; then
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y \
    build-essential \
    bison \
    gawk \
    m4 \
    texinfo \
    patch \
    python3 \
    wget \
    curl \
    xz-utils \
    bzip2 \
    gzip \
    tar \
    diffutils \
    findutils \
    grep \
    sed \
    coreutils \
    binutils \
    make \
    perl \
    file \
    git
else
  echo "[WARN] apt-get not found; skipping automatic package installation."
  echo "       Please ensure your distro's build-essential equivalents are installed."
fi

echo ""
echo "=== [2/3] Checking critical symlinks (/bin/sh, /usr/bin/yacc, /usr/bin/awk) ==="
if [[ "$(readlink -f /bin/sh)" != *"bash"* ]]; then
  echo "[FIX] /bin/sh points to $(readlink -f /bin/sh); switching symlink to /bin/bash..."
  ln -sf /bin/bash /bin/sh
else
  echo "[OK]  /bin/sh -> $(readlink -f /bin/sh)"
fi

echo ""
echo "=== [3/3] Running LFS 13.1 Host System Version Check ==="
LC_ALL=C
PATH=/usr/bin:/bin

ERRORS=0

bail() {
  echo "[FATAL] $1"
  exit 1
}

ver_check() {
  local name="$1"
  local cmd="$2"
  local min_ver="$3"

  if ! type -p "${cmd}" >/dev/null 2>&1; then
    echo "[ERROR] Cannot find ${name} (${cmd})"
    ERRORS=$((ERRORS + 1))
    return
  fi

  local ver
  ver="$("${cmd}" --version 2>&1 | head -n2 | grep -oE '[0-9]+(\.[0-9]+)+' | head -n1 || true)"
  if [[ -z "${ver}" ]]; then
    echo "[WARN]  ${name}: could not parse version string"
    return
  fi

  if printf '%s\n%s\n' "${min_ver}" "${ver}" | sort --version-sort --check >/dev/null 2>&1; then
    printf "[OK]    %-12s %-10s (minimum: %s)\n" "${name}" "${ver}" "${min_ver}"
  else
    printf "[ERROR] %-12s %-10s is TOO OLD (minimum: %s)\n" "${name}" "${ver}" "${min_ver}"
    ERRORS=$((ERRORS + 1))
  fi
}

ver_kernel() {
  local min_ver="$1"
  local kver
  kver="$(uname -r | grep -oE '^[0-9]+(\.[0-9]+)+' || true)"
  if printf '%s\n%s\n' "${min_ver}" "${kver}" | sort --version-sort --check >/dev/null 2>&1; then
    printf "[OK]    %-12s %-10s (minimum: %s)\n" "Linux Kernel" "${kver}" "${min_ver}"
  else
    printf "[ERROR] %-12s %-10s is TOO OLD (minimum: %s)\n" "Linux Kernel" "${kver}" "${min_ver}"
    ERRORS=$((ERRORS + 1))
  fi
}

# Core LFS 13.1 tool minimum versions
ver_check "Bash"       bash       3.2
ver_check "Binutils"   ld         2.13.1
ver_check "Bison"      bison      2.7
ver_check "Coreutils"  chown      8.1
ver_check "Diffutils"  diff       2.8.1
ver_check "Findutils"  find       4.2.31
ver_check "Gawk"       gawk       4.0.1
ver_check "GCC"        gcc        5.4
ver_check "GCC (C++)"  g++        5.4
ver_check "Grep"       grep       2.5.1a
ver_check "Gzip"       gzip       1.3.12
ver_check "M4"         m4         1.4.10
ver_check "Make"       make       4.0
ver_check "Patch"      patch      2.5.4
ver_check "Perl"       perl       5.8.8
ver_check "Python"     python3    3.4
ver_check "Sed"        sed        4.1.5
ver_check "Tar"        tar        1.22
ver_check "Texinfo"    makeinfo   5.0
ver_check "Xz"         xz         5.0.0
ver_kernel 5.4

# Symlink aliases check
echo ""
for pair in "sh:bash" "awk:gawk" "yacc:bison"; do
  link_name="${pair%%:*}"
  expected="${pair##*:}"
  target="$(readlink -f "$(command -v "${link_name}" 2>/dev/null || echo /bin/${link_name})")"
  if [[ "${target}" == *"${expected}"* ]] || [[ "${link_name}" == "yacc" && -x /usr/bin/yacc ]]; then
    echo "[OK]    ${link_name} -> ${target}"
  else
    echo "[ERROR] ${link_name} points to '${target}', expected '${expected}'"
    ERRORS=$((ERRORS + 1))
  fi
done

# Verify g++ can actually compile and link a C++ binary
echo ""
if echo 'int main(){return 0;}' | g++ -x c++ - -o /tmp/lfs_gxx_test; then
  echo "[OK]    g++ compilation test passed"
  rm -f /tmp/lfs_gxx_test
else
  echo "[ERROR] g++ failed to compile a test program!"
  ERRORS=$((ERRORS + 1))
fi

echo "[INFO]  Logical CPU cores available for parallel builds: $(nproc)"
echo ""

if [[ "${ERRORS}" -eq 0 ]]; then
  echo "=================================================================="
  echo " SUCCESS: Host VM meets all LFS 13.1 prerequisites!"
  echo " Next step: Partition /dev/sdb (docs/01-vmware-setup.md), then run"
  echo "            sudo bash scripts/01-mount-lfs.sh /dev/sdb2 /dev/sdb1"
  echo "=================================================================="
else
  echo "=================================================================="
  echo " FAILED: ${ERRORS} prerequisite check(s) failed. Fix errors above."
  echo "=================================================================="
  exit 1
fi
