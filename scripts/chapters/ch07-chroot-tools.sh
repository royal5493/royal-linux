#!/usr/bin/env bash
# ==============================================================================
# ch07-chroot-tools.sh — LFS 13.1-systemd Chapter 7 (Inside Chroot)
# ==============================================================================
# Run INSIDE chroot via:
#   sudo bash scripts/04-enter-chroot.sh "/root/ch07-chroot-tools.sh"
#
# What this script does (Chapters 7.5 through 7.13):
#   7.5  Creates standard Linux FHS directory hierarchy (/boot, /home, /var...)
#   7.6  Creates essential /etc/mtab, /etc/hosts, /etc/passwd, /etc/group, logs
#   7.7  Gettext-1.0          7.11 Mpdecimal-4.0.1
#   7.8  Bison-3.8.2          7.12 Python-3.14.7
#   7.9  Perl-5.44.0          7.13 Texinfo-7.3
#   7.10 Zlib-1.3.2           7.14 Util-linux-2.42.2
#   7.15 Cleans up temporary docs, .la files, and retires /tools!
# ==============================================================================

set -euo pipefail

# Safety guard: ensure we are truly INSIDE the chroot (not on host Debian!)
if [[ ! -d /sources || -f /etc/debian_version ]]; then
  echo "[ERROR] Refusing to run: this script MUST run INSIDE the LFS chroot!"
  exit 1
fi

: "${MAKEFLAGS:=-j$(nproc)}"

SRC_DIR="/sources"
LOG_DIR="/root/build-logs/ch07"
TIMING_FILE="${LOG_DIR}/timings.txt"
SBU_BASELINE=53

echo "=================================================================="
echo " Starting LFS 13.1-systemd Chapter 7 (Inside Chroot!)"
echo "   uid       = $(id -u)"
echo "   PATH      = ${PATH}"
echo "   MAKEFLAGS = ${MAKEFLAGS}"
echo "=================================================================="

# ------------------------------------------------------------------------------
# 7.5 Creating Directories
# ------------------------------------------------------------------------------
echo ">>> [7.5] Creating standard Linux FHS directory tree..."
mkdir -pv /{boot,home,mnt,opt,srv}
mkdir -pv /etc/{opt,sysconfig}
mkdir -pv /lib/firmware
mkdir -pv /media/{floppy,cdrom}
mkdir -pv /usr/{,local/}{include,src}
mkdir -pv /usr/lib/locale
mkdir -pv /usr/local/{bin,lib,sbin}
mkdir -pv /usr/{,local/}share/{color,dict,doc,info,locale,man}
mkdir -pv /usr/{,local/}share/{misc,terminfo,zoneinfo}
mkdir -pv /usr/{,local/}share/man/man{1..8}
mkdir -pv /var/{cache,local,log,mail,opt,spool}
mkdir -pv /var/lib/{color,misc,locate}

ln -sfv /run /var/run
ln -sfv /run/lock /var/lock

install -dv -m 0750 /root
install -dv -m 1777 /tmp /var/tmp

mkdir -pv "${LOG_DIR}"
touch "${TIMING_FILE}"

# ------------------------------------------------------------------------------
# 7.6 Creating Essential Files and Symlinks
# ------------------------------------------------------------------------------
echo ">>> [7.6] Creating /etc/mtab, /etc/hosts, /etc/passwd, /etc/group, log files..."
ln -sfv /proc/self/mounts /etc/mtab

cat > /etc/hosts << EOF
127.0.0.1  localhost $(hostname)
::1        localhost
EOF

cat > /etc/passwd << "EOF"
root:x:0:0:root:/root:/bin/bash
bin:x:1:1:bin:/dev/null:/usr/bin/false
daemon:x:6:6:Daemon User:/dev/null:/usr/bin/false
messagebus:x:18:18:D-Bus Message Daemon User:/run/dbus:/usr/bin/false
systemd-journal-gateway:x:73:73:systemd Journal Gateway:/:/usr/bin/false
systemd-journal-remote:x:74:74:systemd Journal Remote:/:/usr/bin/false
systemd-journal-upload:x:75:75:systemd Journal Upload:/:/usr/bin/false
systemd-network:x:76:76:systemd Network Management:/:/usr/bin/false
systemd-resolve:x:77:77:systemd Resolver:/:/usr/bin/false
systemd-timesync:x:78:78:systemd Time Synchronization:/:/usr/bin/false
systemd-coredump:x:79:79:systemd Core Dumper:/:/usr/bin/false
uuidd:x:80:80:UUID Generation Daemon User:/dev/null:/usr/bin/false
systemd-oom:x:81:81:systemd Out Of Memory Daemon:/:/usr/bin/false
nobody:x:65534:65534:Unprivileged User:/dev/null:/usr/bin/false
EOF

cat > /etc/group << "EOF"
root:x:0:
bin:x:1:daemon
sys:x:2:
kmem:x:3:
tape:x:4:
tty:x:5:
daemon:x:6:
floppy:x:7:
disk:x:8:
lp:x:9:
dialout:x:10:
audio:x:11:
video:x:12:
utmp:x:13:
clock:x:14:
cdrom:x:15:
adm:x:16:
messagebus:x:18:
systemd-journal:x:23:
input:x:24:
mail:x:34:
kvm:x:61:
systemd-journal-gateway:x:73:
systemd-journal-remote:x:74:
systemd-journal-upload:x:75:
systemd-network:x:76:
systemd-resolve:x:77:
systemd-timesync:x:78:
systemd-coredump:x:79:
uuidd:x:80:
systemd-oom:x:81:
wheel:x:97:
users:x:999:
nogroup:x:65534:
EOF

echo "tester:x:101:101::/home/tester:/bin/bash" >> /etc/passwd
echo "tester:x:101:" >> /etc/group
install -o tester -d /home/tester

touch /var/log/{btmp,lastlog,faillog,wtmp}
chgrp -v utmp /var/log/lastlog
chmod -v 664  /var/log/lastlog
chmod -v 600  /var/log/btmp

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
  echo ">>> [${id}/8] Building ${label}..."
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

build_gettext() {
  ./configure --disable-shared
  make
  cp -v gettext-tools/src/{msgfmt,msgmerge,xgettext} /usr/bin
}

build_bison() {
  ./configure --prefix=/usr --docdir=/usr/share/doc/bison-3.8.2
  make
  make install
}

build_perl() {
  sh Configure -des                                         \
               -D prefix=/usr                               \
               -D vendorprefix=/usr                         \
               -D useshrplib                                \
               -D privlib=/usr/lib/perl5/5.44/core_perl     \
               -D archlib=/usr/lib/perl5/5.44/core_perl     \
               -D sitelib=/usr/lib/perl5/5.44/site_perl     \
               -D sitearch=/usr/lib/perl5/5.44/site_perl    \
               -D vendorlib=/usr/lib/perl5/5.44/vendor_perl \
               -D vendorarch=/usr/lib/perl5/5.44/vendor_perl
  make
  make install
}

build_zlib() {
  ./configure --prefix=/usr
  make
  make install
  rm -fv /usr/lib/libz.a
}

build_mpdecimal() {
  ./configure --prefix=/usr --disable-static --docdir=/usr/share/doc/mpdecimal-4.0.1
  make
  make install
}

build_python() {
  ./configure --prefix=/usr       \
              --enable-shared     \
              --without-ensurepip \
              --without-static-libpython
  make
  make install
}

build_texinfo() {
  ./configure --prefix=/usr
  make
  make install
}

build_util_linux() {
  mkdir -pv /var/lib/hwclock
  ./configure --libdir=/usr/lib                       \
              --runstatedir=/run                      \
              --disable-chfn-chsh                     \
              --disable-login                         \
              --disable-nologin                       \
              --disable-su                            \
              --disable-setpriv                       \
              --disable-runuser                       \
              --disable-pylibmount                    \
              --disable-static                        \
              --disable-liblastlog2                   \
              --without-python                        \
              ADJTIME_PATH=/var/lib/hwclock/adjtime   \
              --docdir=/usr/share/doc/util-linux-2.42.2
  make
  make install
}

run_pkg 01 "7.7  Gettext-1.0"       gettext-1.0.tar.xz      gettext-1.0       build_gettext
run_pkg 02 "7.8  Bison-3.8.2"       bison-3.8.2.tar.xz      bison-3.8.2       build_bison
run_pkg 03 "7.9  Perl-5.44.0"       perl-5.44.0.tar.xz      perl-5.44.0       build_perl
run_pkg 04 "7.10 Zlib-1.3.2"        zlib-1.3.2.tar.gz       zlib-1.3.2        build_zlib
run_pkg 05 "7.11 Mpdecimal-4.0.1"   mpdecimal-4.0.1.tar.gz  mpdecimal-4.0.1   build_mpdecimal
run_pkg 06 "7.12 Python-3.14.7"     Python-3.14.7.tar.xz    Python-3.14.7     build_python
run_pkg 07 "7.13 Texinfo-7.3"       texinfo-7.3.tar.xz      texinfo-7.3       build_texinfo
run_pkg 08 "7.14 Util-linux-2.42.2" util-linux-2.42.2.tar.xz util-linux-2.42.2 build_util_linux

# ------------------------------------------------------------------------------
# 7.15 Cleaning up temporary files & retiring /tools
# ------------------------------------------------------------------------------
echo ""
echo ">>> [7.15] Cleaning temporary docs, .la files, and retiring /tools..."
rm -rf /usr/share/{info,man,doc}/*
find /usr/{lib,libexec} -name '*.la' -delete
rm -rf /tools

echo ""
echo "=================================================================="
echo " SUCCESS: LFS 13.1-systemd Chapter 7 (Chroot Tools) COMPLETE!"
echo " Build Timings Summary:"
cat "${TIMING_FILE}"
echo "=================================================================="
