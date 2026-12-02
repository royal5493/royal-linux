#!/usr/bin/env bash
# ==============================================================================
# ch05-cross-toolchain.sh — LFS 13.1-systemd Chapter 5: Compiling a Cross-Toolchain
# ==============================================================================
# Run as the isolated 'lfs' user:
#   sudo -u lfs env -i HOME=/home/lfs TERM=xterm-256color bash -c \
#     'source /home/lfs/.bashrc && bash ~/linux-from-scratch/scripts/chapters/ch05-cross-toolchain.sh'
#
# Packages built in order:
#   5.2  Binutils-2.47 (Pass 1)       -> Cross-linker & assembler (measures 1 SBU!)
#   5.3  GCC-16.2.0 (Pass 1)          -> Cross-compiler targeting x86_64-lfs-linux-gnu
#   5.4  Linux-7.1.8 API Headers      -> Kernel UAPI headers for Glibc (/usr/include)
#   5.5  Glibc-2.44                   -> C standard library + sanity check
#   5.6  Libstdc++ from GCC-16.2.0    -> C++ standard library for Chapter 6
# ==============================================================================

set -euo pipefail

# Verify we are running as the isolated 'lfs' user with expected env vars
if [[ "$(whoami)" != "lfs" ]]; then
  echo "[ERROR] Chapter 5 MUST be built as user 'lfs' (current user: $(whoami))."
  exit 1
fi

: "${LFS:?LFS variable not set}"
: "${LFS_TGT:?LFS_TGT variable not set}"
: "${MAKEFLAGS:=-j$(nproc)}"

SRC_DIR="${LFS}/sources"
LOG_DIR="${HOME}/build-logs/ch05"
TIMING_FILE="${LOG_DIR}/timings.txt"

mkdir -pv "${LOG_DIR}"
: > "${TIMING_FILE}"

echo "=================================================================="
echo " Starting LFS 13.1-systemd Chapter 5: Cross-Toolchain"
echo "   LFS       = ${LFS}"
echo "   LFS_TGT   = ${LFS_TGT}"
echo "   MAKEFLAGS = ${MAKEFLAGS}"
echo "   PATH      = ${PATH}"
echo "=================================================================="

SBU_SECONDS=0

record_time() {
  local pkg="$1"
  local start_ts="$2"
  local end_ts="$3"
  local elapsed=$((end_ts - start_ts))
  if [[ "${SBU_SECONDS}" -eq 0 ]]; then
    SBU_SECONDS="${elapsed}"
    printf "%-28s %4ds  (1.00 SBU baseline)\n" "${pkg}" "${elapsed}" | tee -a "${TIMING_FILE}"
  else
    local sbu
    sbu="$(awk -v e="${elapsed}" -v b="${SBU_SECONDS}" 'BEGIN { printf "%.2f", (b>0 ? e/b : 0) }')"
    printf "%-28s %4ds  (%s SBU)\n" "${pkg}" "${elapsed}" "${sbu}" | tee -a "${TIMING_FILE}"
  fi
}

cd "${SRC_DIR}"

# ------------------------------------------------------------------------------
# 5.2. Binutils-2.47 - Pass 1 (1 SBU Baseline)
# ------------------------------------------------------------------------------
echo ""
echo ">>> [1/5] Building Binutils-2.47 (Pass 1) — Measuring 1 SBU..."
T0=$(date +%s)
rm -rf binutils-2.47
tar -xf binutils-2.47.tar.xz
cd binutils-2.47
mkdir -v build
cd build

../configure \
  --prefix="${LFS}/tools" \
  --with-sysroot="${LFS}" \
  --target="${LFS_TGT}" \
  --disable-nls \
  --enable-gprofng=no \
  --disable-werror \
  --enable-new-dtags \
  --enable-default-hash-style=gnu \
  > "${LOG_DIR}/01-binutils-pass1-configure.log" 2>&1

make > "${LOG_DIR}/01-binutils-pass1-make.log" 2>&1
make install > "${LOG_DIR}/01-binutils-pass1-install.log" 2>&1

cd "${SRC_DIR}"
rm -rf binutils-2.47
record_time "5.2 Binutils-2.47 (Pass 1)" "${T0}" "$(date +%s)"

# ------------------------------------------------------------------------------
# 5.3. GCC-16.2.0 - Pass 1
# ------------------------------------------------------------------------------
echo ""
echo ">>> [2/5] Building GCC-16.2.0 (Pass 1) — Cross-compiler..."
T0=$(date +%s)
rm -rf gcc-16.2.0
tar -xf gcc-16.2.0.tar.xz
cd gcc-16.2.0

tar -xf ../mpfr-4.2.2.tar.xz && mv -v mpfr-4.2.2 mpfr
tar -xf ../gmp-6.3.0.tar.xz  && mv -v gmp-6.3.0 gmp
tar -xf ../mpc-1.4.1.tar.xz  && mv -v mpc-1.4.1 mpc

# On x86_64, ensure 64-bit libraries go into 'lib' (usr-merged), not 'lib64'
case "$(uname -m)" in
  x86_64)
    sed -e '/m64=/s/lib64/lib/' -i.orig gcc/config/i386/t-linux64
    ;;
esac

mkdir -v build
cd build

../configure \
  --target="${LFS_TGT}" \
  --prefix="${LFS}/tools" \
  --with-glibc-version=2.44 \
  --with-sysroot="${LFS}" \
  --with-newlib \
  --without-headers \
  --enable-default-pie \
  --enable-default-ssp \
  --disable-fixincludes \
  --disable-nls \
  --disable-shared \
  --disable-multilib \
  --disable-threads \
  --disable-libatomic \
  --disable-libgomp \
  --disable-libquadmath \
  --disable-libssp \
  --disable-libvtv \
  --disable-libstdcxx \
  --enable-languages=c,c++ \
  > "${LOG_DIR}/02-gcc-pass1-configure.log" 2>&1

make > "${LOG_DIR}/02-gcc-pass1-make.log" 2>&1
make install > "${LOG_DIR}/02-gcc-pass1-install.log" 2>&1

# Generate full internal limits.h header so Glibc & Chapter 6 see system limits
cat ../gcc/{limitx,glimits,limity}.h > "$("${LFS_TGT}-gcc" -print-file-name=include)/limits.h"

cd "${SRC_DIR}"
rm -rf gcc-16.2.0
record_time "5.3 GCC-16.2.0 (Pass 1)" "${T0}" "$(date +%s)"

# ------------------------------------------------------------------------------
# 5.4. Linux-7.1.8 API Headers
# ------------------------------------------------------------------------------
echo ""
echo ">>> [3/5] Installing Linux-7.1.8 API Headers..."
T0=$(date +%s)
rm -rf linux-7.1.8
tar -xf linux-7.1.8.tar.xz
cd linux-7.1.8

make mrproper > "${LOG_DIR}/03-linux-headers.log" 2>&1
make headers >> "${LOG_DIR}/03-linux-headers.log" 2>&1
find usr/include -type f ! -name '*.h' -delete
cp -rv usr/include "${LFS}/usr" >> "${LOG_DIR}/03-linux-headers.log" 2>&1

cd "${SRC_DIR}"
rm -rf linux-7.1.8
record_time "5.4 Linux-7.1.8 API Headers" "${T0}" "$(date +%s)"

# ------------------------------------------------------------------------------
# 5.5. Glibc-2.44
# ------------------------------------------------------------------------------
echo ""
echo ">>> [4/5] Building Glibc-2.44 (C Standard Library)..."
T0=$(date +%s)
rm -rf glibc-2.44
tar -xf glibc-2.44.tar.xz
cd glibc-2.44

case "$(uname -m)" in
  i?86)
    ln -sfv ld-linux.so.2 "${LFS}/lib/ld-lsb.so.3"
    ;;
  x86_64)
    ln -sfv ../lib/ld-linux-x86-64.so.2 "${LFS}/lib64"
    ln -sfv ../lib/ld-linux-x86-64.so.2 "${LFS}/lib64/ld-lsb-x86-64.so.3"
    ;;
esac

patch -Np1 -i ../glibc-fhs-1.patch > "${LOG_DIR}/04-glibc-patch.log" 2>&1
patch -Np1 -i ../glibc-2.44-upstream_fixes-1.patch >> "${LOG_DIR}/04-glibc-patch.log" 2>&1

mkdir -v build
cd build

echo "rootsbindir=/usr/sbin" > configparms

../configure \
  --prefix=/usr \
  --host="${LFS_TGT}" \
  --build="$(../scripts/config.guess)" \
  --disable-nscd \
  libc_cv_slibdir=/usr/lib \
  --enable-kernel=5.10 \
  > "${LOG_DIR}/04-glibc-configure.log" 2>&1

make > "${LOG_DIR}/04-glibc-make.log" 2>&1
make DESTDIR="${LFS}" install > "${LOG_DIR}/04-glibc-install.log" 2>&1

# Fix hard-coded path to executable loader in ldd
sed '/RTLDLIST=/s@/usr@@g' -i "${LFS}/usr/bin/ldd"

# --- CRITICAL CHAPTER 5.5 TOOLCHAIN SANITY CHECK ---
echo ""
echo "=== Running Chapter 5.5 Cross-Toolchain Sanity Check ==="
echo 'int main(){}' | "${LFS_TGT}-gcc" -x c - -v -Wl,--verbose &> dummy.log
INTERP="$("${LFS_TGT}-readelf" -l a.out | grep ': /lib' || true)"
echo "Dynamic linker: ${INTERP}"
if [[ "${INTERP}" != *"/lib64/ld-linux-x86-64.so.2"* ]]; then
  echo "[FATAL] Cross-toolchain sanity check FAILED! Expected /lib64/ld-linux-x86-64.so.2"
  cat dummy.log
  exit 1
fi
grep -E -o "${LFS}/lib.*/S?crt[1in].*succeeded" dummy.log
grep -B3 "^ ${LFS}/usr/include" dummy.log
grep 'SEARCH.*/usr/lib' dummy.log | sed 's|; |\n|g'
grep "/lib.*/libc.so.6 " dummy.log
grep found dummy.log
rm -v a.out dummy.log
echo "[OK] Cross-toolchain sanity check PASSED!"

cd "${SRC_DIR}"
rm -rf glibc-2.44
record_time "5.5 Glibc-2.44" "${T0}" "$(date +%s)"

# ------------------------------------------------------------------------------
# 5.6. Libstdc++ from GCC-16.2.0
# ------------------------------------------------------------------------------
echo ""
echo ">>> [5/5] Building Libstdc++ (from GCC-16.2.0)..."
T0=$(date +%s)
rm -rf gcc-16.2.0
tar -xf gcc-16.2.0.tar.xz
cd gcc-16.2.0
mkdir -v build
cd build

../libstdc++-v3/configure \
  --host="${LFS_TGT}" \
  --build="$(../config.guess)" \
  CXX="${LFS_TGT}-gcc" \
  --prefix=/usr \
  --disable-multilib \
  --disable-nls \
  --disable-libstdcxx-pch \
  --with-gxx-include-dir="/tools/${LFS_TGT}/include/c++/16.2.0" \
  > "${LOG_DIR}/05-libstdcxx-configure.log" 2>&1

make > "${LOG_DIR}/05-libstdcxx-make.log" 2>&1
make DESTDIR="${LFS}" install > "${LOG_DIR}/05-libstdcxx-install.log" 2>&1

# Remove libtool archive files that are harmful for cross-compilation
rm -v "${LFS}"/usr/lib/lib{stdc++{,exp,fs},supc++}.la

cd "${SRC_DIR}"
rm -rf gcc-16.2.0
record_time "5.6 Libstdc++ (GCC-16.2.0)" "${T0}" "$(date +%s)"

echo ""
echo "=================================================================="
echo " SUCCESS: LFS 13.1-systemd Chapter 5 (Cross-Toolchain) COMPLETE!"
echo " Build Timings Summary:"
cat "${TIMING_FILE}"
echo "=================================================================="
