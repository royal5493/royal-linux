#!/usr/bin/env bash
# ==============================================================================
# ch09-10-config-kernel-grub.sh — Royal Linux (LFS 13.1-systemd) Chapters 9 & 10
# ==============================================================================
# Run INSIDE chroot via:
#   sudo bash scripts/04-enter-chroot.sh "bash /root/ch09-10-config-kernel-grub.sh"
#
# What this script does:
#   Chapter 9:  Configures systemd-networkd (DHCP), /etc/hostname (royal-linux),
#               /etc/hosts, /etc/locale.conf, /etc/vconsole.conf, /etc/inputrc,
#               /etc/shells, /etc/profile, and Royal Linux /etc/os-release!
#   Chapter 10: Writes /etc/fstab (UUID-based), configures & compiles Linux 7.1.8
#               with all LFS 13.1 systemd + VMware drivers built-in (LSI Logic
#               SCSI, SATA AHCI, E1000, VMWGFX DRM, EXT4, DEVTMPFS), installs
#               GRUB-2.14 to /dev/sdb (MBR), and writes /boot/grub/grub.cfg.
# ==============================================================================

set -euo pipefail

if [[ ! -d /sources || -f /etc/debian_version ]]; then
  echo "[ERROR] Refusing to run: MUST execute inside the LFS chroot!"
  exit 1
fi

: "${MAKEFLAGS:=-j$(nproc)}"
export MAKEFLAGS

LOG_DIR="/root/build-logs/ch09-10"
mkdir -pv "${LOG_DIR}"

LFS_DISK="/dev/sdb"
ROOT_UUID="80be5b48-ab1b-447a-9479-921b70b7de48"
ROOT_PARTUUID="1e1be968-02"
SWAP_UUID="c88b2a89-99b1-4ad9-b113-0680b310efdb"

echo "=================================================================="
echo " Starting Chapters 9 & 10 — Royal Linux (LFS 13.1-systemd)"
echo "=================================================================="

# ==============================================================================
# CHAPTER 9: SYSTEM CONFIGURATION
# ==============================================================================
echo ">>> [Ch. 9] Configuring systemd-networkd (DHCP on Ethernet)..."
mkdir -pv /etc/systemd/network
cat > /etc/systemd/network/10-eth-dhcp.network << "EOF"
[Match]
Name=en* eth*

[Network]
DHCP=yes

[DHCPv4]
UseDomains=true
EOF

# Use systemd-resolved stub or fallback DNS cleanly
ln -sfv /run/systemd/resolve/resolv.conf /etc/resolv.conf

echo ">>> [Ch. 9] Setting hostname, hosts, locale, console, shells & Royal Linux branding..."
echo "royal-linux" > /etc/hostname

cat > /etc/hosts << "EOF"
127.0.0.1 localhost
127.0.1.1 royal-linux
::1       localhost ip6-localhost ip6-loopback
ff02::1   ip6-allnodes
ff02::2   ip6-allrouters
EOF

cat > /etc/adjtime << "EOF"
0.0 0 0.0
0
LOCAL
EOF

cat > /etc/vconsole.conf << "EOF"
KEYMAP=us
FONT=Lat2-Terminus16
EOF

cat > /etc/locale.conf << "EOF"
LANG=en_US.UTF-8
EOF

cat > /etc/inputrc << "EOF"
# Begin /etc/inputrc
set horizontal-scroll-mode Off
set meta-flag On
set input-meta On
set convert-meta Off
set output-meta On
set bell-style none

"\eOd": backward-word
"\eOc": forward-word
"\e[1~": beginning-of-line
"\e[4~": end-of-line
"\e[5~": beginning-of-history
"\e[6~": end-of-history
"\e[3~": delete-char
"\e[2~": quoted-insert
"\eOH": beginning-of-line
"\eOF": end-of-line
"\e[H": beginning-of-line
"\e[F": end-of-line
# End /etc/inputrc
EOF

cat > /etc/shells << "EOF"
/bin/sh
/bin/bash
EOF

cat > /etc/profile << "EOF"
export LANG=en_US.UTF-8
export PATH=/usr/bin:/usr/sbin
export PS1='\[\e[1;36m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\$ '
EOF

# Disable screen clearing on tty1 so you can see boot messages cleanly
mkdir -pv /etc/systemd/system/getty@tty1.service.d
cat > /etc/systemd/system/getty@tty1.service.d/noclear.conf << "EOF"
[Service]
TTYVTDisallocate=no
EOF

# Royal Linux OS Identity (Chapter 11.1)
echo "13.1-systemd" > /etc/lfs-release

cat > /etc/lsb-release << "EOF"
DISTRIB_ID="Royal Linux"
DISTRIB_RELEASE="13.1-systemd"
DISTRIB_CODENAME="royal-linux"
DISTRIB_DESCRIPTION="Royal Linux (Built from LFS 13.1-systemd)"
EOF

cat > /etc/os-release << "EOF"
NAME="Royal Linux"
VERSION="13.1-systemd"
ID=royal-linux
ID_LIKE=lfs
PRETTY_NAME="Royal Linux 13.1-systemd (LFS)"
VERSION_CODENAME="royal-linux"
HOME_URL="https://github.com/royal5493/linux-from-scratch"
RELEASE_TYPE="stable"
EOF

cat > /etc/issue << "EOF"

  ============================================================
    Welcome to Royal Linux 13.1-systemd (Linux \r \m)
    Built from Scratch — \l
  ============================================================

EOF

# ==============================================================================
# CHAPTER 10.2: /etc/fstab (UUID-based so it boots as /dev/sda standalone!)
# ==============================================================================
echo ">>> [Ch. 10.2] Writing /etc/fstab..."
cat > /etc/fstab << EOF
# Begin /etc/fstab — Royal Linux 13.1-systemd
# <file system>                                <mount-point>  <type>  <options>  <dump>  <fsck>
UUID=${ROOT_UUID}                              /              ext4    defaults   1       1
UUID=${SWAP_UUID}                              swap           swap    pri=1      0       0
# End /etc/fstab
EOF

# ==============================================================================
# CHAPTER 10.3: LINUX KERNEL 7.1.8 (Configured for LFS 13.1 + VMware + BLFS GUI)
# ==============================================================================
echo ">>> [Ch. 10.3] Extracting and configuring Linux Kernel 7.1.8..."
T0=$(date +%s)
cd /sources
rm -rf linux-7.1.8
tar -xf linux-7.1.8.tar.xz
cd linux-7.1.8

make mrproper > "${LOG_DIR}/kernel-prep.log" 2>&1
make defconfig >> "${LOG_DIR}/kernel-prep.log" 2>&1

# Apply LFS 13.1-systemd + VMware Workstation Pro + future BLFS GUI options
./scripts/config \
  --disable WERROR \
  --enable  PSI \
  --disable PSI_DEFAULT_DISABLED \
  --disable IKHEADERS \
  --enable  CGROUPS \
  --enable  MEMCG \
  --enable  CGROUP_SCHED \
  --disable RT_GROUP_SCHED \
  --enable  CGROUP_PIDS \
  --enable  CGROUP_FREEZER \
  --enable  CGROUP_BPF \
  --enable  BPF_SYSCALL \
  --enable  AUTOFS_FS \
  --enable  FHANDLE \
  --enable  SECCOMP \
  --enable  INOTIFY_USER \
  --enable  RELOCATABLE \
  --enable  RANDOMIZE_BASE \
  --enable  STACKPROTECTOR \
  --enable  STACKPROTECTOR_STRONG \
  --enable  X86_X2APIC \
  --enable  PCI \
  --enable  PCI_MSI \
  --enable  IOMMU_SUPPORT \
  --enable  IRQ_REMAP \
  --enable  NET \
  --enable  INET \
  --enable  IPV6 \
  --enable  PACKET \
  --disable UEVENT_HELPER \
  --enable  DEVTMPFS \
  --enable  DEVTMPFS_MOUNT \
  --disable FW_LOADER_USER_HELPER \
  --enable  DMIID \
  --enable  SYSFB_SIMPLEFB \
  --enable  TTY \
  --disable LEGACY_TIOCSTI \
  --enable  FB \
  --enable  DRM \
  --enable  DRM_PANIC \
  --enable  DRM_FBDEV_EMULATION \
  --enable  DRM_SIMPLEDRM \
  --enable  DRM_VMWGFX \
  --enable  FRAMEBUFFER_CONSOLE \
  --enable  TMPFS \
  --enable  TMPFS_POSIX_ACL \
  --enable  EXT4_FS \
  --enable  EXT4_FS_POSIX_ACL \
  --enable  EXT4_FS_SECURITY \
  --enable  VFAT_FS \
  --enable  NLS_CODEPAGE_437 \
  --enable  NLS_ISO8859_1 \
  --enable  SCSI \
  --enable  BLK_DEV_SD \
  --enable  BLK_DEV_SR \
  --enable  SCSI_SPI_ATTRS \
  --enable  SCSI_LOWLEVEL \
  --enable  FUSION \
  --enable  FUSION_SPI \
  --enable  FUSION_SAS \
  --enable  VMWARE_PVSCSI \
  --enable  ATA \
  --enable  SATA_AHCI \
  --enable  ATA_PIIX \
  --enable  BLK_DEV_NVME \
  --enable  NETDEVICES \
  --enable  ETHERNET \
  --enable  NET_VENDOR_INTEL \
  --enable  E1000 \
  --enable  E1000E \
  --enable  VMXNET3 \
  --enable  VMWARE_BALLOON \
  --enable  VMWARE_VMCI \
  --enable  INPUT_EVDEV \
  --enable  USB_SUPPORT \
  --enable  USB \
  --enable  USB_XHCI_HCD \
  --enable  USB_EHCI_HCD \
  --enable  USB_EHCI_PCI \
  --enable  USB_UHCI_HCD \
  --enable  USB_HID \
  --enable  HID_GENERIC \
  --enable  SND \
  --enable  SND_PCI \
  --enable  SND_ENS1371 \
  --enable  SND_HDA_INTEL

make olddefconfig >> "${LOG_DIR}/kernel-prep.log" 2>&1

echo ">>> [Ch. 10.3] Compiling Linux Kernel 7.1.8 (MAKEFLAGS=${MAKEFLAGS})..."
make > "${LOG_DIR}/kernel-make.log" 2>&1
make modules_install > "${LOG_DIR}/kernel-modules.log" 2>&1

cp -iv arch/x86/boot/bzImage /boot/vmlinuz-7.1.8-royal-linux
cp -iv System.map            /boot/System.map-7.1.8
cp -iv .config               /boot/config-7.1.8

install -v -d /usr/share/doc/linux-7.1.8
cp -r Documentation/* /usr/share/doc/linux-7.1.8 || true

K_ELAPSED=$(( $(date +%s) - T0 ))
echo "Linux-7.1.8 Kernel compiled & installed in ${K_ELAPSED}s!"

cd /sources
rm -rf linux-7.1.8

# ==============================================================================
# CHAPTER 10.4: INSTALL GRUB-2.14 TO DEDICATED LFS DISK (/dev/sdb)
# ==============================================================================
echo ">>> [Ch. 10.4] Installing GRUB-2.14 to ${LFS_DISK} (BIOS i386-pc)..."
grub-install "${LFS_DISK}" --target=i386-pc > "${LOG_DIR}/grub-install.log" 2>&1

cat > /boot/grub/grub.cfg << EOF
# Begin /boot/grub/grub.cfg — Royal Linux 13.1-systemd
set default=0
set timeout=5

insmod part_msdos
insmod ext2

set root=(hd0,2)
set gfxpayload=1024x768x32

menuentry "Royal Linux 13.1-systemd (Linux 7.1.8)" {
        linux   /boot/vmlinuz-7.1.8-royal-linux root=PARTUUID=${ROOT_PARTUUID} ro
}

menuentry "Royal Linux 13.1-systemd (Linux 7.1.8 — Recovery Shell)" {
        linux   /boot/vmlinuz-7.1.8-royal-linux root=PARTUUID=${ROOT_PARTUUID} ro init=/bin/bash
}
EOF

echo ""
echo "=== Verifying /boot contents ==="
ls -lh /boot /boot/grub/grub.cfg

echo ""
echo "=================================================================="
echo " SUCCESS: Royal Linux (LFS 13.1-systemd) Chapters 9 & 10 COMPLETE!"
echo "   Kernel : /boot/vmlinuz-7.1.8-royal-linux (${K_ELAPSED}s)"
echo "   GRUB   : Installed on ${LFS_DISK} (root=PARTUUID=${ROOT_PARTUUID})"
echo "   Login  : root / lfs"
echo "=================================================================="
