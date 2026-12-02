#!/usr/bin/env bash
# ==============================================================================
# ch08-part3-system-boot.sh — LFS 13.1-systemd Chapter 8 Part 3 (Packages 60-80)
# ==============================================================================
# Builds Bootloader (GRUB), Systemd, D-Bus, Networking, Editor & Cleanup:
#   60 Diffutils-3.12    67 Libpipeline-1.5.8  74 Jinja2-3.1.6
#   61 Findutils-4.11.0  68 Make-4.4.1         75 Systemd-261.2
#   62 Groff-1.24.1      69 Patch-2.8          76 D-Bus-1.16.2
#   63 GRUB-2.14         70 Tar-1.35           77 Man-DB-2.13.1
#   64 Gzip-1.14         71 Texinfo-7.3        78 Procps-ng-4.0.7
#   65 IPRoute2-7.1.0    72 Vim-9.2.1025       79 Util-linux-2.42.2
#   66 Kbd-2.10.0        73 MarkupSafe-3.0.3   80 E2fsprogs-1.47.4
#   + Chapter 8.84 Final Cleanup
# ==============================================================================

set -euo pipefail

if [[ ! -d /sources || -f /etc/debian_version ]]; then
  echo "[ERROR] Refusing to run: MUST execute inside the LFS chroot!"
  exit 1
fi

: "${MAKEFLAGS:=-j$(nproc)}"
export MAKEFLAGS

SRC_DIR="/sources"
LOG_DIR="/root/build-logs/ch08-part3"
TIMING_FILE="${LOG_DIR}/timings.txt"
SBU_BASELINE=53

mkdir -pv "${LOG_DIR}"
touch "${TIMING_FILE}"

echo "=================================================================="
echo " Starting LFS 13.1-systemd Chapter 8 — Part 3 (Packages 60-80)"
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
    echo "[SKIP] [${id}/80] ${label} (already built)"
    return 0
  fi

  echo ">>> [${id}/80] Building ${label}..."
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
  printf "%-30s %4ds  (%s SBU)\n" "${label}" "${elapsed}" "${sbu}" | tee -a "${TIMING_FILE}"
  touch "${marker}"
}

build_diffutils() {
  ./configure --prefix=/usr
  make
  make install
}

build_findutils() {
  ./configure --prefix=/usr --localstatedir=/var/lib/locate
  make
  make install
}

build_groff() {
  PAGE=A4 ./configure --prefix=/usr
  make -j1
  make install
}

build_grub() {
  unset {C,CPP,CXX,LD}FLAGS || true
  sed 's/--image-base/--nonexist-linker-option/' -i configure
  # Build BIOS (i386-pc) target
  ./configure --prefix=/usr     \
              --sysconfdir=/etc \
              --disable-efiemu  \
              --disable-werror
  make
  make install
  # Also build x86_64 EFI target for flexibility
  make clean
  ./configure --prefix=/usr       \
              --sysconfdir=/etc   \
              --target=x86_64     \
              --with-platform=efi \
              --disable-efiemu    \
              --disable-werror
  make
  make install
}

build_gzip() {
  ./configure --prefix=/usr
  make
  make install
}

build_iproute2() {
  sed -i /ARPD/d Makefile
  rm -fv man/man8/arpd.8
  make NETNS_RUN_DIR=/run/netns
  make SBINDIR=/usr/sbin install
  install -vDm644 COPYING README* -t /usr/share/doc/iproute2-7.1.0
}

build_kbd() {
  patch -Np1 -i ../kbd-2.10.0-backspace-1.patch
  sed -i '/RESIZECONS_PROGS=/s/yes/no/' configure
  sed -i 's/resizecons.8 //' docs/man/man8/Makefile.in
  ./configure --prefix=/usr --disable-vlock
  make
  make install
  cp -R -v docs/doc -T /usr/share/doc/kbd-2.10.0
}

build_libpipeline() {
  ./configure --prefix=/usr
  make
  make install
}

build_make() {
  ./configure --prefix=/usr
  make
  make install
}

build_patch() {
  ./configure --prefix=/usr
  make
  make install
}

build_tar() {
  patch -Np1 -i ../tar-1.35-acl_fix-1.patch
  FORCE_UNSAFE_CONFIGURE=1 ./configure --prefix=/usr
  make
  make install
  make -C doc install-html docdir=/usr/share/doc/tar-1.35
}

build_texinfo() {
  ./configure --prefix=/usr
  make
  make install
  make TEXMF=/usr/share/texmf install-tex
  pushd /usr/share/info
    rm -fv dir
    for f in *; do
      install-info "$f" dir 2>/dev/null || true
    done
  popd
}

build_vim() {
  echo '#define SYS_VIMRC_FILE "/etc/vimrc"' >> src/feature.h
  ./configure --prefix=/usr
  make
  make install
  ln -sfv vim /usr/bin/vi
  for L in /usr/share/man/{,*/}man1/vim.1; do
    [[ -e "$L" ]] && ln -sfv vim.1 "$(dirname "$L")/vi.1"
  done
  ln -sfv ../vim/vim92/doc /usr/share/doc/vim-9.2.1025
  cat > /etc/vimrc << "EOF"
" Begin /etc/vimrc
source $VIMRUNTIME/defaults.vim
let skip_defaults_vim=1
set nocompatible
set backspace=2
set mouse=
syntax on
if (&term == "xterm") || (&term == "putty")
  set background=dark
endif
" End /etc/vimrc
EOF
}

build_markupsafe() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist Markupsafe
}

build_jinja2() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist Jinja2
}

build_systemd() {
  sed -e 's/GROUP="render"/GROUP="video"/' \
      -e 's/GROUP="sgx", //'               \
      -i rules.d/50-udev-default.rules.in
  mkdir -p build
  cd build
  meson setup ..                \
        --prefix=/usr           \
        --buildtype=release     \
        -D default-dnssec=no    \
        -D firstboot=false      \
        -D install-tests=false  \
        -D ldconfig=false       \
        -D sysusers=false       \
        -D rpmmacrosdir=no      \
        -D homed=disabled       \
        -D man=disabled         \
        -D mode=release         \
        -D pamconfdir=no        \
        -D dev-kvm-mode=0660    \
        -D nobody-group=nogroup \
        -D sysupdate=disabled   \
        -D ukify=disabled       \
        -D docdir=/usr/share/doc/systemd-261.2
  ninja
  ninja install
  tar -xf ../../systemd-man-pages-261.2.tar.xz \
      --no-same-owner --strip-components=1     \
      -C /usr/share/man
  systemd-machine-id-setup
  systemctl preset-all
}

build_dbus() {
  mkdir -p build
  cd build
  meson setup --prefix=/usr --buildtype=release --wrap-mode=nofallback ..
  ninja
  ninja install
  ln -sfv /etc/machine-id /var/lib/dbus
}

build_man_db() {
  ./configure --prefix=/usr                       \
              --docdir=/usr/share/doc/man-db-2.13.1 \
              --sysconfdir=/etc                   \
              --disable-setuid                    \
              --enable-cache-owner=bin            \
              --with-browser=/usr/bin/lynx        \
              --with-vgrind=/usr/bin/vgrind       \
              --with-grap=/usr/bin/grap
  make
  make install
}

build_procps() {
  ./configure --prefix=/usr                         \
              --docdir=/usr/share/doc/procps-ng-4.0.7 \
              --disable-static                      \
              --disable-kill                        \
              --enable-watch8bit                    \
              --with-systemd
  make
  make install
}

build_util_linux() {
  ./configure --bindir=/usr/bin     \
              --libdir=/usr/lib     \
              --runstatedir=/run    \
              --sbindir=/usr/sbin   \
              --disable-chfn-chsh   \
              --disable-login       \
              --disable-nologin     \
              --disable-su          \
              --disable-setpriv     \
              --disable-runuser     \
              --disable-pylibmount  \
              --disable-liblastlog2 \
              --disable-static      \
              --without-python      \
              ADJTIME_PATH=/var/lib/hwclock/adjtime \
              --docdir=/usr/share/doc/util-linux-2.42.2
  make
  make install
}

build_e2fsprogs() {
  mkdir -v build
  cd build
  ../configure --prefix=/usr       \
               --sysconfdir=/etc   \
               --enable-elf-shlibs \
               --disable-libblkid  \
               --disable-libuuid   \
               --disable-uuidd     \
               --disable-fsck
  make
  make install
  rm -fv /usr/lib/{libcom_err,libe2p,libext2fs,libss}.a
  gunzip -fv /usr/share/info/libext2fs.info.gz || true
  install-info --dir-file=/usr/share/info/dir /usr/share/info/libext2fs.info || true
  makeinfo -o doc/com_err.info ../lib/et/com_err.texinfo
  install -v -m644 doc/com_err.info /usr/share/info
  install-info --dir-file=/usr/share/info/dir /usr/share/info/com_err.info || true
  sed 's/metadata_csum_seed,//' -i /etc/mke2fs.conf
}

run_pkg 60 "8.62 Diffutils-3.12"    diffutils-3.12.tar.xz    diffutils-3.12    build_diffutils
run_pkg 61 "8.63 Findutils-4.11.0"  findutils-4.11.0.tar.xz  findutils-4.11.0  build_findutils
run_pkg 62 "8.64 Groff-1.24.1"      groff-1.24.1.tar.gz      groff-1.24.1      build_groff
run_pkg 63 "8.65 GRUB-2.14"         grub-2.14.tar.xz         grub-2.14         build_grub
run_pkg 64 "8.66 Gzip-1.14"         gzip-1.14.tar.xz         gzip-1.14         build_gzip
run_pkg 65 "8.67 IPRoute2-7.1.0"    iproute2-7.1.0.tar.xz    iproute2-7.1.0    build_iproute2
run_pkg 66 "8.68 Kbd-2.10.0"        kbd-2.10.0.tar.xz        kbd-2.10.0        build_kbd
run_pkg 67 "8.69 Libpipeline-1.5.8" libpipeline-1.5.8.tar.gz libpipeline-1.5.8 build_libpipeline
run_pkg 68 "8.70 Make-4.4.1"        make-4.4.1.tar.gz        make-4.4.1        build_make
run_pkg 69 "8.71 Patch-2.8"         patch-2.8.tar.xz         patch-2.8         build_patch
run_pkg 70 "8.72 Tar-1.35"          tar-1.35.tar.xz          tar-1.35          build_tar
run_pkg 71 "8.73 Texinfo-7.3"       texinfo-7.3.tar.xz       texinfo-7.3       build_texinfo
run_pkg 72 "8.74 Vim-9.2.1025"      vim-9.2.1025.tar.gz      vim-9.2.1025      build_vim
run_pkg 73 "8.75 MarkupSafe-3.0.3"  markupsafe-3.0.3.tar.gz  markupsafe-3.0.3  build_markupsafe
run_pkg 74 "8.76 Jinja2-3.1.6"      jinja2-3.1.6.tar.gz      jinja2-3.1.6      build_jinja2
run_pkg 75 "8.77 Systemd-261.2"     systemd-261.2.tar.gz     systemd-261.2     build_systemd
run_pkg 76 "8.78 D-Bus-1.16.2"      dbus-1.16.2.tar.xz       dbus-1.16.2       build_dbus
run_pkg 77 "8.79 Man-DB-2.13.1"     man-db-2.13.1.tar.xz     man-db-2.13.1     build_man_db
run_pkg 78 "8.80 Procps-ng-4.0.7"   procps-ng-4.0.7.tar.xz   procps-ng-4.0.7   build_procps
run_pkg 79 "8.81 Util-linux-2.42.2" util-linux-2.42.2.tar.xz util-linux-2.42.2 build_util_linux
run_pkg 80 "8.82 E2fsprogs-1.47.4"  e2fsprogs-1.47.4.tar.gz  e2fsprogs-1.47.4  build_e2fsprogs

# --- Chapter 8.84 Cleanup ---
echo ""
echo ">>> [8.84] Cleaning up temporary files, .la archives, and tester user..."
rm -rf /tmp/{*,.??*} 2>/dev/null || true
find /usr/lib /usr/libexec -name '*.la' -delete
find /usr -depth -name "$(uname -m)-lfs-linux-gnu*" -exec rm -rf {} +
if id -u tester >/dev/null 2>&1; then
  userdel -r tester
fi

echo ""
echo "=================================================================="
echo " SUCCESS: Chapter 8 Part 3 (Packages 60-80 + Cleanup) COMPLETE!"
echo "=================================================================="
