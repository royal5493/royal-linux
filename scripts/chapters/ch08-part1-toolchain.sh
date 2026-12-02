#!/usr/bin/env bash
# ==============================================================================
# ch08-part1-toolchain.sh — LFS 13.1-systemd Chapter 8 Part 1 (Packages 1-30)
# ==============================================================================
# Builds Core Base + Final Native Toolchain inside chroot:
#   01 Man-pages-6.18      11 PCRE2-10.47       21 GMP-6.3.0
#   02 Iana-Etc-20260805   12 M4-1.4.21         22 MPFR-4.2.2
#   03 Glibc-2.44          13 Bc-7.0.3          23 MPC-1.4.1
#   04 Zlib-1.3.2          14 Flex-2.6.4        24 Attr-2.6.0
#   05 Bzip2-1.0.8         15 Tcl-8.6.18        25 Acl-2.4.0
#   06 Xz-5.8.3            16 Expect-5.45.4     26 Libcap-2.78
#   07 Lz4-1.10.0          17 DejaGNU-1.6.3     27 Libxcrypt-4.5.2
#   08 Zstd-1.5.7          18 Ninja-1.13.2      28 Shadow-4.20.2
#   09 File-5.48           19 Pkgconf-3.0.5     29 Gawk-5.4.1
#   10 Readline-8.3        20 Binutils-2.47     30 GCC-16.2.0 (+ sanity check)
# ==============================================================================

set -euo pipefail

if [[ ! -d /sources || -f /etc/debian_version ]]; then
  echo "[ERROR] Refusing to run: MUST execute inside the LFS chroot!"
  exit 1
fi

: "${MAKEFLAGS:=-j$(nproc)}"
export MAKEFLAGS

SRC_DIR="/sources"
LOG_DIR="/root/build-logs/ch08-part1"
TIMING_FILE="${LOG_DIR}/timings.txt"
SBU_BASELINE=53

mkdir -pv "${LOG_DIR}"
touch "${TIMING_FILE}"

echo "=================================================================="
echo " Starting LFS 13.1-systemd Chapter 8 — Part 1 (Packages 1-30)"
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
    echo "[SKIP] [${id}/30] ${label} (already built)"
    return 0
  fi

  echo ">>> [${id}/30] Building ${label}..."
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

build_man_pages() {
  rm -v man3/crypt*
  make -R GIT=false prefix=/usr install
}

build_iana_etc() {
  cp -v services protocols /etc
}

build_glibc() {
  patch -Np1 -i ../glibc-fhs-1.patch
  patch -Np1 -i ../glibc-2.44-upstream_fixes-1.patch

  mkdir -v build
  cd build

  ../configure --prefix=/usr                   \
               --disable-werror                \
               --disable-nscd                  \
               libc_cv_slibdir=/usr/lib        \
               --enable-stack-protector=strong \
               --enable-kernel=5.10
  make
  touch /etc/ld.so.conf
  sed '/test-installation/s@$(PERL)@echo not running@' -i ../Makefile
  rm -f /usr/sbin/nscd

  make DESTDIR="${PWD}/dest" install
  install -vm755 dest/usr/lib/*.so.* /usr/lib

  local DIR
  DIR="$(dirname "$(gcc -print-libgcc-file-name)")"
  [ -e "${DIR}/include/limits.h" ]    || mv "${DIR}/include"{-fixed,}/limits.h
  [ -e "${DIR}/include/syslimits.h" ] || mv "${DIR}/include"{-fixed,}/syslimits.h
  rm -rfv "${DIR}/include-fixed/"*

  make install
  sed '/RTLDLIST=/s@/usr@@g' -i /usr/bin/ldd

  localedef -i C -f UTF-8 C.UTF-8
  localedef -i en_GB -f ISO-8859-1 en_GB
  localedef -i en_GB -f UTF-8 en_GB.UTF-8
  localedef -i en_US -f ISO-8859-1 en_US
  localedef -i en_US -f UTF-8 en_US.UTF-8
  localedef -i de_DE -f ISO-8859-1 de_DE
  localedef -i de_DE -f UTF-8 de_DE.UTF-8
  localedef -i fr_FR -f UTF-8 fr_FR.UTF-8
  localedef -i ja_JP -f UTF-8 ja_JP.UTF-8

  cat > /etc/nsswitch.conf << "EOF"
# Begin /etc/nsswitch.conf

passwd: files systemd
group: files systemd
shadow: files systemd

hosts: mymachines resolve [!UNAVAIL=return] files myhostname dns
networks: files

protocols: files
services: files
ethers: files
rpc: files

# End /etc/nsswitch.conf
EOF

  tar -xf ../../tzdata2026c.tar.gz
  local ZONEINFO=/usr/share/zoneinfo
  mkdir -pv "${ZONEINFO}"/{posix,right}
  for tz in etcetera southamerica northamerica europe africa antarctica \
            asia australasia backward; do
    zic -L /dev/null   -d "${ZONEINFO}"       "${tz}"
    zic -L /dev/null   -d "${ZONEINFO}/posix" "${tz}"
    zic -L leapseconds -d "${ZONEINFO}/right" "${tz}"
  done
  cp -v zone.tab zone1970.tab iso3166.tab "${ZONEINFO}"
  zic -d "${ZONEINFO}" -p America/New_York
  ln -sfv /usr/share/zoneinfo/Asia/Kolkata /etc/localtime

  cat > /etc/ld.so.conf << "EOF"
# Begin /etc/ld.so.conf
/usr/local/lib
/opt/lib

# Add an include directory
include /etc/ld.so.conf.d/*.conf
EOF
  mkdir -pv /etc/ld.so.conf.d
}

build_zlib() {
  ./configure --prefix=/usr
  make
  make install
  rm -fv /usr/lib/libz.a
}

build_bzip2() {
  patch -Np1 -i ../bzip2-1.0.8-install_docs-1.patch
  sed -i 's@\(ln -s -f \)$(PREFIX)/bin/@\1@' Makefile
  sed -i "s@(PREFIX)/man@(PREFIX)/share/man@g" Makefile
  make -f Makefile-libbz2_so
  make clean
  make
  make PREFIX=/usr install
  cp -av libbz2.so.* /usr/lib
  ln -sfv libbz2.so.1.0.8 /usr/lib/libbz2.so
  ln -sfv libbz2.so.1.0.8 /usr/lib/libbz2.so.1
  cp -v bzip2-shared /usr/bin/bzip2
  for i in /usr/bin/{bzcat,bunzip2}; do
    ln -sfv bzip2 "$i"
  done
  rm -fv /usr/lib/libbz2.a
}

build_xz() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/xz-5.8.3
  make
  make install
}

build_lz4() {
  make BUILD_STATIC=no PREFIX=/usr
  make BUILD_STATIC=no PREFIX=/usr install
}

build_zstd() {
  make prefix=/usr
  make prefix=/usr install
  rm -fv /usr/lib/libzstd.a
}

build_file() {
  ./configure --prefix=/usr
  make
  make install
}

build_readline() {
  sed -i '/MV.*old/d' Makefile.in
  sed -i '/{OLDSUFF}/c:' support/shlib-install
  sed -i 's/-Wl,-rpath,[^ ]*//' support/shobj-conf
  sed -e '270a\
     else\
       chars_avail = 1;'      \
      -e '288i\   result = -1;' \
      -i.orig input.c
  ./configure --prefix=/usr --disable-static --with-curses --docdir=/usr/share/doc/readline-8.3
  make SHLIB_LIBS="-lncursesw"
  make install
  install -v -m644 doc/*.{ps,pdf,html,dvi} /usr/share/doc/readline-8.3 || true
}

build_pcre2() {
  ./configure --prefix=/usr                       \
              --docdir=/usr/share/doc/pcre2-10.47 \
              --enable-unicode                    \
              --enable-jit                        \
              --enable-pcre2-16                   \
              --enable-pcre2-32                   \
              --enable-pcre2grep-libz             \
              --enable-pcre2grep-libbz2           \
              --enable-pcre2test-libreadline      \
              --disable-static
  make
  make install
}

build_m4() {
  ./configure --prefix=/usr
  make
  make install
}

build_bc() {
  CC='gcc -std=c99' ./configure --prefix=/usr -G -O3 -r
  make
  make install
}

build_flex() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/flex-2.6.4
  make
  make install
  ln -sfv flex   /usr/bin/lex
  ln -sfv flex.1 /usr/share/man/man1/lex.1
}

build_tcl() {
  local SRCDIR
  SRCDIR="$(pwd)"
  cd unix
  ./configure --prefix=/usr --mandir=/usr/share/man --disable-rpath
  make
  sed -e "s|${SRCDIR}/unix|/usr/lib|" \
      -e "s|${SRCDIR}|/usr/include|"  \
      -i tclConfig.sh
  sed -e "s|${SRCDIR}/unix/pkgs/tdbc1.1.13|/usr/lib/tdbc1.1.13|" \
      -e "s|${SRCDIR}/pkgs/tdbc1.1.13/generic|/usr/include|"     \
      -e "s|${SRCDIR}/pkgs/tdbc1.1.13/library|/usr/lib/tcl8.6|"  \
      -e "s|${SRCDIR}/pkgs/tdbc1.1.13|/usr/include|"             \
      -i pkgs/tdbc1.1.13/tdbcConfig.sh
  sed -e "s|${SRCDIR}/unix/pkgs/itcl4.3.7|/usr/lib/itcl4.3.7|" \
      -e "s|${SRCDIR}/pkgs/itcl4.3.7/generic|/usr/include|"    \
      -e "s|${SRCDIR}/pkgs/itcl4.3.7|/usr/include|"            \
      -i pkgs/itcl4.3.7/itclConfig.sh
  make install
  chmod 644 /usr/lib/libtclstub8.6.a
  chmod -v u+w /usr/lib/libtcl8.6.so
  make install-private-headers
  ln -sfv tclsh8.6 /usr/bin/tclsh
  mv -v /usr/share/man/man3/{Thread,Tcl_Thread}.3
}

build_expect() {
  python3 -c 'from pty import spawn; spawn(["echo", "ok"])'
  patch -Np1 -i ../expect-5.45.4-gcc15-1.patch
  ./configure --prefix=/usr           \
              --with-tcl=/usr/lib     \
              --enable-shared         \
              --disable-rpath         \
              --mandir=/usr/share/man \
              --with-tclinclude=/usr/include
  make
  make install
  ln -svf expect5.45.4/libexpect5.45.4.so /usr/lib
}

build_dejagnu() {
  mkdir -v build
  cd build
  ../configure --prefix=/usr
  makeinfo --html --no-split -o doc/dejagnu.html ../doc/dejagnu.texi
  makeinfo --plaintext       -o doc/dejagnu.txt  ../doc/dejagnu.texi
  make install
  install -v -dm755 /usr/share/doc/dejagnu-1.6.3
  install -v -m644  doc/dejagnu.{html,txt} /usr/share/doc/dejagnu-1.6.3
}

build_ninja() {
  sed -i '/int Guess/a \
  int   j = 0;\
  char* jobs = getenv( "NINJAJOBS" );\
  if ( jobs != NULL ) j = atoi( jobs );\
  if ( j > 0 ) return j;\
' src/ninja.cc
  python3 configure.py --bootstrap --verbose
  install -vm755 ninja /usr/bin/
  install -vDm644 misc/bash-completion /usr/share/bash-completion/completions/ninja
  install -vDm644 misc/zsh-completion  /usr/share/zsh/site-functions/_ninja
}

build_pkgconf() {
  tar -xf ../meson-1.12.0.tar.gz
  mkdir -v build
  cd build
  python3 ../meson-1.12.0/meson.py setup --prefix=/usr --buildtype=release ..
  ninja
  ninja install
  rm -rf /usr/share/doc/pkgconf-3.0.5
  mv /usr/share/doc/pkgconf{,-3.0.5}
  ln -sfv pkgconf   /usr/bin/pkg-config
  ln -sfv pkgconf.1 /usr/share/man/man1/pkg-config.1
}

build_binutils() {
  mkdir -v build
  cd build
  ../configure --prefix=/usr             \
               --sysconfdir=/etc         \
               --enable-ld=default       \
               --enable-plugins          \
               --enable-shared           \
               --disable-werror          \
               --enable-64-bit-bfd       \
               --enable-new-dtags        \
               --with-system-zlib        \
               --with-lib-path=/usr/lib  \
               --enable-default-hash-style=gnu
  make tooldir=/usr
  make tooldir=/usr install
  rm -rfv /usr/lib/lib{bfd,ctf,ctf-nobfd,gprofng,opcodes,sframe}.a /usr/share/doc/gprofng/
}

build_gmp() {
  sed -i '/long long t1;/,+1s/()/(...)/' configure
  ./configure --prefix=/usr --enable-cxx --disable-static --docdir=/usr/share/doc/gmp-6.3.0
  make
  make html
  make install
  make install-html
}

build_mpfr() {
  ./configure --prefix=/usr --disable-static --enable-thread-safe --docdir=/usr/share/doc/mpfr-4.2.2
  make
  make html
  make install
  make install-html
}

build_mpc() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/mpc-1.4.1
  make
  make html
  make install
  make install-html
}

build_attr() {
  ./configure --prefix=/usr --disable-static --sysconfdir=/etc --docdir=/usr/share/doc/attr-2.6.0
  make
  make install
}

build_acl() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/acl-2.4.0
  make
  make install
}

build_libcap() {
  sed -i '/install -m.*STA/d' libcap/Makefile
  make prefix=/usr lib=lib
  make prefix=/usr lib=lib install
}

build_libxcrypt() {
  sed -i '/strchr/s/const//' lib/crypt-{sm3,gost}-yescrypt.c
  ./configure --prefix=/usr                \
              --enable-hashes=strong,glibc \
              --enable-obsolete-api=no     \
              --disable-static             \
              --disable-failure-tokens
  make
  make install
  make distclean
  ./configure --prefix=/usr                \
              --enable-hashes=strong,glibc \
              --enable-obsolete-api=glibc  \
              --disable-static             \
              --disable-failure-tokens
  make
  cp -av --remove-destination .libs/libcrypt.so.1* /usr/lib
}

build_shadow() {
  find man -name Makefile.in -exec sed -i 's/getspnam\.3 / /' {} \;
  find man -name Makefile.in -exec sed -i 's/passwd\.5 / /'   {} \;
  sed -e 's:#ENCRYPT_METHOD SHA512:ENCRYPT_METHOD YESCRYPT:' \
      -e 's:/var/spool/mail:/var/mail:'                      \
      -e '/PATH=/{s@/sbin:@@;s@/bin:@@}'                     \
      -i etc/login.defs
  touch /usr/bin/passwd
  ./configure --sysconfdir=/etc               \
              --disable-static                \
              --with-{b,yes}crypt             \
              --without-libbsd                \
              --disable-logind                \
              --with-group-name-max-length=32
  make
  make exec_prefix=/usr install
  make -C man install-man
  pwconv
  grpconv
  mkdir -p /etc/default
  useradd -D --gid 999
  sed -i '/MAIL/s/yes/no/' /etc/default/useradd
  touch /etc/sub{u,g}id
  echo "root:lfs" | chpasswd
}

build_gawk() {
  sed -i 's/extras//' Makefile.in
  ./configure --prefix=/usr
  make
  rm -f /usr/bin/gawk-5.4.1
  make install
  ln -sfv gawk.1 /usr/share/man/man1/awk.1
  install -vDm644 doc/{awkforai.txt,*.{eps,pdf,jpg}} -t /usr/share/doc/gawk-5.4.1
}

build_gcc() {
  case "$(uname -m)" in
    x86_64)
      sed -e '/m64=/s/lib64/lib/' -i.orig gcc/config/i386/t-linux64
      ;;
  esac
  mkdir -v build
  cd build
  ../configure --prefix=/usr            \
               LD=ld                    \
               --enable-languages=c,c++ \
               --enable-default-pie     \
               --enable-default-ssp     \
               --enable-host-pie        \
               --enable-targets=all     \
               --disable-multilib       \
               --disable-bootstrap      \
               --disable-fixincludes    \
               --with-system-zlib
  make
  make install
  chown -v -R root:root "$(gcc -print-file-name=include)"{,-fixed}
  ln -sfvr /usr/bin/cpp /usr/lib
  ln -sfv gcc.1 /usr/share/man/man1/cc.1
  mkdir -pv /usr/lib/bfd-plugins
  ln -sfvr "$(gcc -print-prog-name=liblto_plugin.so)" /usr/lib/bfd-plugins/
  mkdir -pv /usr/share/gdb/auto-load/usr/lib
  mv -v /usr/lib/*gdb.py /usr/share/gdb/auto-load/usr/lib || true
}

run_pkg 01 "8.3  Man-pages-6.18"     man-pages-6.18.tar.xz       man-pages-6.18      build_man_pages
run_pkg 02 "8.4  Iana-Etc-20260805"  iana-etc-20260805.tar.gz    iana-etc-20260805   build_iana_etc
run_pkg 03 "8.5  Glibc-2.44"         glibc-2.44.tar.xz           glibc-2.44          build_glibc
run_pkg 04 "8.6  Zlib-1.3.2"         zlib-1.3.2.tar.gz           zlib-1.3.2          build_zlib
run_pkg 05 "8.7  Bzip2-1.0.8"        bzip2-1.0.8.tar.gz          bzip2-1.0.8         build_bzip2
run_pkg 06 "8.8  Xz-5.8.3"           xz-5.8.3.tar.xz             xz-5.8.3            build_xz
run_pkg 07 "8.9  Lz4-1.10.0"         lz4-1.10.0.tar.gz           lz4-1.10.0          build_lz4
run_pkg 08 "8.10 Zstd-1.5.7"         zstd-1.5.7.tar.gz           zstd-1.5.7          build_zstd
run_pkg 09 "8.11 File-5.48"          file-5.48.tar.gz            file-5.48           build_file
run_pkg 10 "8.12 Readline-8.3"       readline-8.3.tar.gz         readline-8.3        build_readline
run_pkg 11 "8.13 PCRE2-10.47"        pcre2-10.47.tar.bz2         pcre2-10.47         build_pcre2
run_pkg 12 "8.14 M4-1.4.21"          m4-1.4.21.tar.xz            m4-1.4.21           build_m4
run_pkg 13 "8.15 Bc-7.0.3"           bc-7.0.3.tar.xz             bc-7.0.3            build_bc
run_pkg 14 "8.16 Flex-2.6.4"         flex-2.6.4.tar.gz           flex-2.6.4          build_flex
run_pkg 15 "8.17 Tcl-8.6.18"         tcl8.6.18-src.tar.gz        tcl8.6.18           build_tcl
run_pkg 16 "8.18 Expect-5.45.4"      expect5.45.4.tar.gz         expect5.45.4        build_expect
run_pkg 17 "8.19 DejaGNU-1.6.3"      dejagnu-1.6.3.tar.gz        dejagnu-1.6.3       build_dejagnu
run_pkg 18 "8.20 Ninja-1.13.2"       ninja-1.13.2.tar.gz         ninja-1.13.2        build_ninja
run_pkg 19 "8.21 Pkgconf-3.0.5"      pkgconf-3.0.5.tar.xz        pkgconf-3.0.5       build_pkgconf
run_pkg 20 "8.22 Binutils-2.47"      binutils-2.47.tar.xz        binutils-2.47       build_binutils
run_pkg 21 "8.23 GMP-6.3.0"          gmp-6.3.0.tar.xz            gmp-6.3.0           build_gmp
run_pkg 22 "8.24 MPFR-4.2.2"         mpfr-4.2.2.tar.xz           mpfr-4.2.2          build_mpfr
run_pkg 23 "8.25 MPC-1.4.1"          mpc-1.4.1.tar.xz            mpc-1.4.1           build_mpc
run_pkg 24 "8.26 Attr-2.6.0"         attr-2.6.0.tar.gz           attr-2.6.0          build_attr
run_pkg 25 "8.27 Acl-2.4.0"          acl-2.4.0.tar.xz            acl-2.4.0           build_acl
run_pkg 26 "8.28 Libcap-2.78"        libcap-2.78.tar.xz          libcap-2.78         build_libcap
run_pkg 27 "8.29 Libxcrypt-4.5.2"    libxcrypt-4.5.2.tar.xz      libxcrypt-4.5.2     build_libxcrypt
run_pkg 28 "8.30 Shadow-4.20.2"      shadow-4.20.2.tar.xz        shadow-4.20.2       build_shadow
run_pkg 29 "8.31 Gawk-5.4.1"         gawk-5.4.1.tar.xz           gawk-5.4.1          build_gawk
run_pkg 30 "8.32 GCC-16.2.0 (Final)" gcc-16.2.0.tar.xz           gcc-16.2.0          build_gcc

# --- CRITICAL CHAPTER 8 FINAL GCC SANITY CHECK ---
echo ""
echo "=== Running Final Native GCC-16.2.0 Sanity Check ==="
cd /tmp
echo 'int main(){}' | cc -x c - -v -Wl,--verbose &> dummy.log
INTERP="$(readelf -l a.out | grep ': /lib' || true)"
echo "Dynamic linker: ${INTERP}"
if [[ "${INTERP}" != *"/lib64/ld-linux-x86-64.so.2"* ]]; then
  echo "[FATAL] Final GCC sanity check FAILED!"
  cat dummy.log
  exit 1
fi
grep -E -o '/usr/lib.*/S?crt[1in].*succeeded' dummy.log
grep -B4 '^ /usr/include' dummy.log
grep 'SEARCH.*/usr/lib' dummy.log | sed 's|; |\n|g'
grep "/lib.*/libc.so.6 " dummy.log
grep found dummy.log
rm -v a.out dummy.log

echo ""
echo "=================================================================="
echo " SUCCESS: Chapter 8 Part 1 (30 Base + Final Toolchain Pkgs) DONE!"
echo "=================================================================="
