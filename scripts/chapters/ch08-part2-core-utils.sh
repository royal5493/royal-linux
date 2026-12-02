#!/usr/bin/env bash
# ==============================================================================
# ch08-part2-core-utils.sh — LFS 13.1-systemd Chapter 8 Part 2 (Packages 31-59)
# ==============================================================================
# Builds Core Libraries, Interpreters, OpenSSL, Python, Meson & Coreutils:
#   31 Ncurses-6.6      41 Expat-2.8.3       51 Mpdecimal-4.0.1
#   32 Sed-4.10         42 Inetutils-2.8     52 Python-3.14.7
#   33 Psmisc-23.7      43 Less-704          53 Flit-Core-4.0.2
#   34 Gettext-1.0      44 Perl-5.44.0       54 Packaging-26.3
#   35 Bison-3.8.2      45 Autoconf-2.73     55 Wheel-0.48.0
#   36 Grep-3.12        46 Automake-1.18.1   56 Setuptools-84.0.0
#   37 Bash-5.3         47 OpenSSL-4.0.1     57 Meson-1.12.0
#   38 Libtool-2.6.2    48 Libelf-0.195      58 Kmod-34.2
#   39 GDBM-1.26        49 Libffi-3.8.0      59 Coreutils-9.11
#   40 Gperf-3.3        50 SQLite-3.53.4
# ==============================================================================

set -euo pipefail

if [[ ! -d /sources || -f /etc/debian_version ]]; then
  echo "[ERROR] Refusing to run: MUST execute inside the LFS chroot!"
  exit 1
fi

: "${MAKEFLAGS:=-j$(nproc)}"
export MAKEFLAGS

SRC_DIR="/sources"
LOG_DIR="/root/build-logs/ch08-part2"
TIMING_FILE="${LOG_DIR}/timings.txt"
SBU_BASELINE=53

mkdir -pv "${LOG_DIR}"
touch "${TIMING_FILE}"

echo "=================================================================="
echo " Starting LFS 13.1-systemd Chapter 8 — Part 2 (Packages 31-59)"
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
    echo "[SKIP] [${id}/59] ${label} (already built)"
    return 0
  fi

  echo ">>> [${id}/59] Building ${label}..."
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

build_ncurses() {
  ./configure --prefix=/usr                               \
              --mandir=/usr/share/man                     \
              --with-shared                               \
              --without-debug                             \
              --without-normal                            \
              --with-cxx-shared                           \
              --enable-pc-files                           \
              --with-pkg-config-libdir=/usr/lib/pkgconfig
  make
  make DESTDIR="${PWD}/dest" install
  sed -e 's/^#if.*XOPEN.*$/#if 1/' -i dest/usr/include/curses.h
  cp --remove-destination -av dest/* /
  for lib in ncurses form panel menu; do
    ln -sfv "lib${lib}w.so" "/usr/lib/lib${lib}.so"
    ln -sfv "${lib}w.pc"    "/usr/lib/pkgconfig/${lib}.pc"
  done
  ln -sfv libncursesw.so /usr/lib/libcurses.so
  cp -v -R doc -T /usr/share/doc/ncurses-6.6
  make distclean
  ./configure --prefix=/usr         \
              --with-shared         \
              --without-normal      \
              --without-debug       \
              --without-cxx-binding \
              --with-abi-version=5
  make sources libs
  cp -av lib/lib*.so.5* /usr/lib
}

build_sed() {
  ./configure --prefix=/usr
  make
  make html
  make install
  install -vDm644 doc/sed.html -t /usr/share/doc/sed-4.10
}

build_psmisc() {
  ./configure --prefix=/usr
  make
  make install
}

build_gettext() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/gettext-1.0
  make
  make install
  chmod -v 0755 /usr/lib/preloadable_libintl.so
}

build_bison() {
  ./configure --prefix=/usr --docdir=/usr/share/doc/bison-3.8.2
  make
  make install
}

build_grep() {
  sed -i "s/echo/#echo/" src/egrep.sh
  ./configure --prefix=/usr
  make
  make install
}

build_bash() {
  ./configure --prefix=/usr                 \
              --without-bash-malloc         \
              --with-installed-readline     \
              --docdir=/usr/share/doc/bash-5.3
  make
  make install
}

build_libtool() {
  ./configure --prefix=/usr
  make
  make install
  rm -fv /usr/lib/libltdl.a
}

build_gdbm() {
  ./configure --prefix=/usr --disable-static --enable-libgdbm-compat
  make
  make install
}

build_gperf() {
  ./configure --prefix=/usr --docdir=/usr/share/doc/gperf-3.3
  make
  make install
}

build_expat() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/expat-2.8.3
  make
  make install
  install -v -m644 doc/*.{html,css} /usr/share/doc/expat-2.8.3
}

build_inetutils() {
  sed -i 's/def HAVE_TERMCAP_TGETENT/ 1/' telnet/telnet.c
  ./configure --prefix=/usr        \
              --bindir=/usr/bin    \
              --localstatedir=/var \
              --disable-logger     \
              --disable-whois      \
              --disable-rcp        \
              --disable-rexec      \
              --disable-rlogin     \
              --disable-rsh        \
              --disable-servers
  make
  make install
  mv -v /usr/{,s}bin/ifconfig
}

build_less() {
  ./configure --prefix=/usr --sysconfdir=/etc
  make
  make install
}

build_perl() {
  export BUILD_ZLIB=False
  export BUILD_BZIP2=0
  sh Configure -des                                          \
               -D prefix=/usr                                \
               -D vendorprefix=/usr                          \
               -D privlib=/usr/lib/perl5/5.44/core_perl      \
               -D archlib=/usr/lib/perl5/5.44/core_perl      \
               -D sitelib=/usr/lib/perl5/5.44/site_perl      \
               -D sitearch=/usr/lib/perl5/5.44/site_perl     \
               -D vendorlib=/usr/lib/perl5/5.44/vendor_perl  \
               -D vendorarch=/usr/lib/perl5/5.44/vendor_perl \
               -D man1dir=/usr/share/man/man1                \
               -D man3dir=/usr/share/man/man3                \
               -D pager="/usr/bin/less -isR"                 \
               -D useshrplib                                 \
               -D usethreads
  make
  make install
  unset BUILD_ZLIB BUILD_BZIP2
}

build_autoconf() {
  ./configure --prefix=/usr
  make
  make install
}

build_automake() {
  ./configure --prefix=/usr --docdir=/usr/share/doc/automake-1.18.1
  make
  make install
}

build_openssl() {
  ./config --prefix=/usr         \
           --openssldir=/etc/ssl \
           --libdir=lib          \
           shared                \
           zlib-dynamic
  make
  make INSTALL_LIBS= MANSUFFIX=ssl install
  rm -rf /usr/share/doc/openssl-4.0.1
  mv -v /usr/share/doc/openssl /usr/share/doc/openssl-4.0.1
  cp -vfr doc/* /usr/share/doc/openssl-4.0.1
}

build_libelf() {
  ./configure --prefix=/usr        \
              --disable-debuginfod \
              --enable-libdebuginfod=dummy
  make -C lib
  make -C libelf
  make -C libelf install
  install -vm644 config/libelf.pc /usr/lib/pkgconfig
  rm -f /usr/lib/libelf.a
}

build_libffi() {
  ./configure --prefix=/usr --disable-static --with-gcc-arch=native
  make
  make install
}

build_sqlite() {
  ./configure --prefix=/usr     \
              --disable-static  \
              --enable-fts{4,5} \
              CPPFLAGS="-D SQLITE_ENABLE_COLUMN_METADATA=1 \
                        -D SQLITE_ENABLE_UNLOCK_NOTIFY=1   \
                        -D SQLITE_ENABLE_DBSTAT_VTAB=1     \
                        -D SQLITE_SECURE_DELETE=1"
  make LDFLAGS.rpath=""
  make install
}

build_mpdecimal() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/mpdecimal-4.0.1
  make
  make install
}

build_python() {
  patch -Np1 -i ../Python-3.14.7-openssl_4-1.patch
  ./configure --prefix=/usr          \
              --enable-shared        \
              --with-system-expat    \
              --enable-optimizations \
              --without-static-libpython
  make
  make install
  cat > /etc/pip.conf << 'EOF'
[global]
root-user-action = ignore
disable-pip-version-check = true
EOF
}

build_flit_core() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist flit_core
}

build_packaging() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist packaging
}

build_wheel() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist wheel
}

build_setuptools() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist setuptools
}

build_meson() {
  pip3 wheel -w dist --no-cache-dir --no-build-isolation --no-deps "${PWD}"
  pip3 install --no-index --find-links dist meson
  install -vDm644 data/shell-completions/bash/meson /usr/share/bash-completion/completions/meson
  install -vDm644 data/shell-completions/zsh/_meson /usr/share/zsh/site-functions/_meson
}

build_kmod() {
  mkdir -p build
  cd build
  meson setup --prefix=/usr .. --buildtype=release -D manpages=false
  ninja
  ninja install
}

build_coreutils() {
  patch -Np1 -i ../coreutils-9.11-i18n-1.patch
  autoreconf -fv
  automake -af
  FORCE_UNSAFE_CONFIGURE=1 ./configure --prefix=/usr
  make
  make install
  mv -v /usr/bin/chroot /usr/sbin
  mv -v /usr/share/man/man1/chroot.1 /usr/share/man/man8/chroot.8
  sed -i 's/"1"/"8"/' /usr/share/man/man8/chroot.8
}

run_pkg 31 "8.33 Ncurses-6.6"       ncurses-6.6.tar.gz            ncurses-6.6              build_ncurses
run_pkg 32 "8.34 Sed-4.10"          sed-4.10.tar.xz               sed-4.10                 build_sed
run_pkg 33 "8.35 Psmisc-23.7"       psmisc-23.7.tar.xz            psmisc-23.7              build_psmisc
run_pkg 34 "8.36 Gettext-1.0"       gettext-1.0.tar.xz            gettext-1.0              build_gettext
run_pkg 35 "8.37 Bison-3.8.2"       bison-3.8.2.tar.xz            bison-3.8.2              build_bison
run_pkg 36 "8.38 Grep-3.12"         grep-3.12.tar.xz              grep-3.12                build_grep
run_pkg 37 "8.39 Bash-5.3"          bash-5.3.tar.gz               bash-5.3                 build_bash
run_pkg 38 "8.40 Libtool-2.6.2"     libtool-2.6.2.tar.xz          libtool-2.6.2            build_libtool
run_pkg 39 "8.41 GDBM-1.26"         gdbm-1.26.tar.gz              gdbm-1.26                build_gdbm
run_pkg 40 "8.42 Gperf-3.3"         gperf-3.3.tar.gz              gperf-3.3                build_gperf
run_pkg 41 "8.43 Expat-2.8.3"       expat-2.8.3.tar.xz            expat-2.8.3              build_expat
run_pkg 42 "8.44 Inetutils-2.8"     inetutils-2.8.tar.gz          inetutils-2.8            build_inetutils
run_pkg 43 "8.45 Less-704"          less-704.tar.gz               less-704                 build_less
run_pkg 44 "8.46 Perl-5.44.0"       perl-5.44.0.tar.xz            perl-5.44.0              build_perl
run_pkg 45 "8.47 Autoconf-2.73"     autoconf-2.73.tar.xz          autoconf-2.73            build_autoconf
run_pkg 46 "8.48 Automake-1.18.1"   automake-1.18.1.tar.xz        automake-1.18.1          build_automake
run_pkg 47 "8.49 OpenSSL-4.0.1"     openssl-4.0.1.tar.gz          openssl-4.0.1            build_openssl
run_pkg 48 "8.50 Libelf-0.195"      elfutils-0.195.tar.bz2        elfutils-0.195           build_libelf
run_pkg 49 "8.51 Libffi-3.8.0"      libffi-3.8.0.tar.gz           libffi-3.8.0             build_libffi
run_pkg 50 "8.52 SQLite-3.53.4"     sqlite-autoconf-3530400.tar.gz sqlite-autoconf-3530400 build_sqlite
run_pkg 51 "8.53 Mpdecimal-4.0.1"   mpdecimal-4.0.1.tar.gz        mpdecimal-4.0.1          build_mpdecimal
run_pkg 52 "8.54 Python-3.14.7"     Python-3.14.7.tar.xz          Python-3.14.7            build_python
run_pkg 53 "8.55 Flit-Core-4.0.2"   flit_core-4.0.2.tar.gz        flit_core-4.0.2          build_flit_core
run_pkg 54 "8.56 Packaging-26.3"    packaging-26.3.tar.gz         packaging-26.3           build_packaging
run_pkg 55 "8.57 Wheel-0.48.0"      wheel-0.48.0.tar.gz           wheel-0.48.0             build_wheel
run_pkg 56 "8.58 Setuptools-84.0"   setuptools-84.0.0.tar.gz      setuptools-84.0.0        build_setuptools
run_pkg 57 "8.59 Meson-1.12.0"      meson-1.12.0.tar.gz           meson-1.12.0             build_meson
run_pkg 58 "8.60 Kmod-34.2"         kmod-34.2.tar.xz              kmod-34.2                build_kmod
run_pkg 59 "8.61 Coreutils-9.11"    coreutils-9.11.tar.xz         coreutils-9.11           build_coreutils

echo ""
echo "=================================================================="
echo " SUCCESS: Chapter 8 Part 2 (Packages 31-59) DONE!"
echo "=================================================================="
