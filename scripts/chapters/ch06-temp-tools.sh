#!/usr/bin/env bash
# ==============================================================================
# ch06-temp-tools.sh — LFS 13.1-systemd Chapter 6: Cross-Compiling Temporary Tools
# ==============================================================================
# Run as the isolated 'lfs' user:
#   sudo -u lfs env -i HOME=/home/lfs TERM=xterm-256color bash -c \
#     'source /home/lfs/.bashrc && bash /home/lfs/ch06-temp-tools.sh'
#
# Builds all 17 temporary userspace packages into $LFS/usr so we can enter
# a clean chroot in Chapter 7 with zero dependencies on the Debian host OS:
#   6.2  M4-1.4.21        6.8  Findutils-4.11.0    6.14 Sed-4.10
#   6.3  Ncurses-6.6      6.9  Gawk-5.4.1          6.15 Tar-1.35
#   6.4  Bash-5.3         6.10 Grep-3.12           6.16 Xz-5.8.3
#   6.5  Coreutils-9.11   6.11 Gzip-1.14           6.17 Binutils-2.47 (Pass 2)
#   6.6  Diffutils-3.12   6.12 Make-4.4.1          6.18 GCC-16.2.0 (Pass 2)
#   6.7  File-5.48        6.13 Patch-2.8
# ==============================================================================

set -euo pipefail

if [[ "$(whoami)" != "lfs" ]]; then
  echo "[ERROR] Chapter 6 MUST be built as user 'lfs' (current user: $(whoami))."
  exit 1
fi

: "${LFS:?LFS variable not set}"
: "${LFS_TGT:?LFS_TGT variable not set}"
: "${MAKEFLAGS:=-j$(nproc)}"

SRC_DIR="${LFS}/sources"
LOG_DIR="${HOME}/build-logs/ch06"
TIMING_FILE="${LOG_DIR}/timings.txt"
SBU_BASELINE=53

mkdir -pv "${LOG_DIR}"
touch "${TIMING_FILE}"

echo "=================================================================="
echo " Starting LFS 13.1-systemd Chapter 6: Temporary Tools (17 pkgs)"
echo "   LFS       = ${LFS}"
echo "   LFS_TGT   = ${LFS_TGT}"
echo "   MAKEFLAGS = ${MAKEFLAGS}"
echo "=================================================================="

run_pkg() {
  local id="$1"
  local label="$2"
  local tarball="$3"
  local srcdir="$4"
  local fn="$5"
  local marker="${LOG_DIR}/.done_${id}"

  if [[ -f "${marker}" ]]; then
    echo "[SKIP] ${label} (already built)"
    return 0
  fi

  echo ""
  echo ">>> [${id}/17] Building ${label}..."
  local t0
  t0=$(date +%s)

  cd "${SRC_DIR}"
  rm -rf "${srcdir}"
  tar -xf "${tarball}"
  cd "${srcdir}"

  "${fn}" > "${LOG_DIR}/${id}-${srcdir}.log" 2>&1

  cd "${SRC_DIR}"
  rm -rf "${srcdir}"

  local elapsed=$(( $(date +%s) - t0 ))
  local sbu
  sbu="$(awk -v e="${elapsed}" -v b="${SBU_BASELINE}" 'BEGIN { printf "%.2f", e/b }')"
  printf "%-28s %4ds  (%s SBU)\n" "${label}" "${elapsed}" "${sbu}" | tee -a "${TIMING_FILE}"
  touch "${marker}"
}

# --- 6.2 M4-1.4.21 ---
build_m4() {
  mkdir -pv "${LFS}/usr/share"
  cat > "${LFS}/usr/share/config.site" << 'EOF'
ac_cv_func_posix_spawn_file_actions_addchdir=yes
ac_cv_func_posix_spawn_file_actions_addfchdir=yes
EOF
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.3 Ncurses-6.6 ---
build_ncurses() {
  mkdir build
  pushd build
    ../configure --prefix="${LFS}/tools" AWK=gawk
    make -C include
    make -C progs tic
    install progs/tic "${LFS}/tools/bin"
  popd

  ./configure --prefix=/usr                \
              --host="${LFS_TGT}"          \
              --build="$(./config.guess)"  \
              --mandir=/usr/share/man      \
              --with-manpage-format=normal \
              --with-shared                \
              --without-normal             \
              --with-cxx-shared            \
              --without-debug              \
              --without-ada                \
              --disable-stripping          \
              AWK=gawk
  make
  make DESTDIR="${LFS}" install
  ln -sfv libncursesw.so "${LFS}/usr/lib/libncurses.so"
  sed -e 's/^#if.*XOPEN.*$/#if 1/' -i "${LFS}/usr/include/curses.h"
}

# --- 6.4 Bash-5.3 ---
build_bash() {
  ./configure --prefix=/usr                        \
              --build="$(sh support/config.guess)" \
              --host="${LFS_TGT}"                  \
              --without-bash-malloc                \
              --docdir=/usr/share/doc/bash-5.3
  make
  make DESTDIR="${LFS}" install
  ln -sfv bash "${LFS}/bin/sh"
}

# --- 6.5 Coreutils-9.11 ---
build_coreutils() {
  ./configure --prefix=/usr                       \
              --host="${LFS_TGT}"                 \
              --build="$(build-aux/config.guess)" \
              --enable-install-program=hostname
  make
  make DESTDIR="${LFS}" install
  mv -v "${LFS}/usr/bin/chroot" "${LFS}/usr/sbin"
  mkdir -pv "${LFS}/usr/share/man/man8"
  mv -v "${LFS}/usr/share/man/man1/chroot.1" "${LFS}/usr/share/man/man8/chroot.8"
  sed -i 's/"1"/"8"/' "${LFS}/usr/share/man/man8/chroot.8"
}

# --- 6.6 Diffutils-3.12 ---
build_diffutils() {
  ./configure --prefix=/usr                       \
              --host="${LFS_TGT}"                 \
              gl_cv_func_strcasecmp_works=yes     \
              --build="$(./build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.7 File-5.48 ---
build_file() {
  mkdir build
  pushd build
    ../configure --disable-bzlib      \
                 --disable-libseccomp \
                 --disable-xzlib      \
                 --disable-zlib
    make
  popd
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(./config.guess)"
  make FILE_COMPILE="$(pwd)/build/src/file"
  make DESTDIR="${LFS}" install
  rm -v "${LFS}/usr/lib/libmagic.la"
}

# --- 6.8 Findutils-4.11.0 ---
build_findutils() {
  ./configure --prefix=/usr                     \
              --localstatedir=/var/lib/locate   \
              --host="${LFS_TGT}"               \
              --build="$(build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.9 Gawk-5.4.1 ---
build_gawk() {
  sed -i 's/extras//' Makefile.in
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.10 Grep-3.12 ---
build_grep() {
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(./build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.11 Gzip-1.14 ---
build_gzip() {
  ./configure --prefix=/usr --host="${LFS_TGT}"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.12 Make-4.4.1 ---
build_make() {
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.13 Patch-2.8 ---
build_patch() {
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.14 Sed-4.10 ---
build_sed() {
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(./build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.15 Tar-1.35 ---
build_tar() {
  ./configure --prefix=/usr --host="${LFS_TGT}" --build="$(build-aux/config.guess)"
  make
  make DESTDIR="${LFS}" install
}

# --- 6.16 Xz-5.8.3 ---
build_xz() {
  ./configure --prefix=/usr                       \
              --host="${LFS_TGT}"                 \
              --build="$(build-aux/config.guess)" \
              --disable-static                    \
              --docdir=/usr/share/doc/xz-5.8.3
  make
  make DESTDIR="${LFS}" install
  rm -v "${LFS}/usr/lib/liblzma.la"
}

# --- 6.17 Binutils-2.47 (Pass 2) ---
build_binutils_pass2() {
  sed '6031s/$add_dir//' -i ltmain.sh
  mkdir -v build
  cd build
  ../configure                     \
    --prefix=/usr                  \
    --build="$(../config.guess)"   \
    --host="${LFS_TGT}"            \
    --disable-nls                  \
    --enable-shared                \
    --enable-gprofng=no            \
    --disable-werror               \
    --enable-64-bit-bfd            \
    --enable-new-dtags             \
    --enable-default-hash-style=gnu
  make
  make DESTDIR="${LFS}" install
  rm -v "${LFS}"/usr/lib/lib{bfd,ctf,ctf-nobfd,opcodes,sframe}.{a,la}
}

# --- 6.18 GCC-16.2.0 (Pass 2) ---
build_gcc_pass2() {
  tar -xf ../mpfr-4.2.2.tar.xz && mv -v mpfr-4.2.2 mpfr
  tar -xf ../gmp-6.3.0.tar.xz  && mv -v gmp-6.3.0 gmp
  tar -xf ../mpc-1.4.1.tar.xz  && mv -v mpc-1.4.1 mpc

  case "$(uname -m)" in
    x86_64)
      sed -e '/m64=/s/lib64/lib/' -i.orig gcc/config/i386/t-linux64
      ;;
  esac

  mkdir -v build
  cd build
  ../configure                                             \
    --build="$(../config.guess)"                           \
    --host="${LFS_TGT}"                                    \
    --target="${LFS_TGT}"                                  \
    --prefix=/usr                                          \
    --with-build-sysroot="${LFS}"                          \
    --enable-default-pie                                   \
    --enable-default-ssp                                   \
    --disable-fixincludes                                  \
    --disable-nls                                          \
    --disable-multilib                                     \
    --disable-libatomic                                    \
    --disable-libgomp                                      \
    --disable-libquadmath                                  \
    --disable-libsanitizer                                 \
    --disable-libssp                                       \
    --disable-libvtv                                       \
    --enable-languages=c,c++                               \
    CXX_FOR_TARGET="${LFS_TGT}-gcc -nostdinc++"            \
    LDFLAGS_FOR_TARGET="-L${PWD}/${LFS_TGT}/libgcc"        \
    target_configargs=gcc_cv_target_thread_file=posix
  make
  make DESTDIR="${LFS}" install
  ln -sfv gcc "${LFS}/usr/bin/cc"
}

# Execute all 17 Chapter 6 packages in strict LFS book order
run_pkg 01 "6.2  M4-1.4.21"           m4-1.4.21.tar.xz       m4-1.4.21        build_m4
run_pkg 02 "6.3  Ncurses-6.6"         ncurses-6.6.tar.gz     ncurses-6.6      build_ncurses
run_pkg 03 "6.4  Bash-5.3"            bash-5.3.tar.gz        bash-5.3         build_bash
run_pkg 04 "6.5  Coreutils-9.11"      coreutils-9.11.tar.xz  coreutils-9.11   build_coreutils
run_pkg 05 "6.6  Diffutils-3.12"      diffutils-3.12.tar.xz  diffutils-3.12   build_diffutils
run_pkg 06 "6.7  File-5.48"           file-5.48.tar.gz       file-5.48        build_file
run_pkg 07 "6.8  Findutils-4.11.0"    findutils-4.11.0.tar.xz findutils-4.11.0 build_findutils
run_pkg 08 "6.9  Gawk-5.4.1"          gawk-5.4.1.tar.xz      gawk-5.4.1       build_gawk
run_pkg 09 "6.10 Grep-3.12"           grep-3.12.tar.xz       grep-3.12        build_grep
run_pkg 10 "6.11 Gzip-1.14"           gzip-1.14.tar.xz       gzip-1.14        build_gzip
run_pkg 11 "6.12 Make-4.4.1"          make-4.4.1.tar.gz      make-4.4.1       build_make
run_pkg 12 "6.13 Patch-2.8"           patch-2.8.tar.xz       patch-2.8        build_patch
run_pkg 13 "6.14 Sed-4.10"            sed-4.10.tar.xz        sed-4.10         build_sed
run_pkg 14 "6.15 Tar-1.35"            tar-1.35.tar.xz        tar-1.35         build_tar
run_pkg 15 "6.16 Xz-5.8.3"            xz-5.8.3.tar.xz        xz-5.8.3         build_xz
run_pkg 16 "6.17 Binutils-2.47 (P2)"  binutils-2.47.tar.xz   binutils-2.47    build_binutils_pass2
run_pkg 17 "6.18 GCC-16.2.0 (P2)"     gcc-16.2.0.tar.xz      gcc-16.2.0       build_gcc_pass2

echo ""
echo "=================================================================="
echo " SUCCESS: LFS 13.1-systemd Chapter 6 (17 Temporary Tools) COMPLETE!"
echo " Build Timings Summary:"
cat "${TIMING_FILE}"
echo "=================================================================="
