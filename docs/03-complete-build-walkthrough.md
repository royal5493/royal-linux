# Royal Linux 13.1-systemd — Complete End-to-End Build Walkthrough

This document walks through **every single step** we performed to build **Royal Linux** from scratch on Windows using **VMware Workstation Pro** and **Linux From Scratch (LFS) 13.1-systemd** — including *why* each phase exists, exact commands & scripts used, measured compile times, and real-world gotchas we solved along the way.

---

## Table of Contents

1. [Phase 0 — Two-Disk VMware Workstation Pro Architecture](#phase-0--two-disk-vmware-workstation-pro-architecture)
2. [Phase 1 — Host Preparation & Verification (Chapter 2)](#phase-1--host-preparation--verification-chapter-2)
3. [Phase 2 — Disk Partitioning & Source Verification (Chapters 2–3)](#phase-2--disk-partitioning--source-verification-chapters-23)
4. [Phase 3 — Isolated Build User & Directory Layout (Chapter 4)](#phase-3--isolated-build-user--directory-layout-chapter-4)
5. [Phase 4 — Cross-Toolchain Bootstrap (Chapter 5)](#phase-4--cross-toolchain-bootstrap-chapter-5)
6. [Phase 5 — Cross-Compiling 17 Temporary Tools (Chapter 6)](#phase-5--cross-compiling-17-temporary-tools-chapter-6)
7. [Phase 6 — Entering Chroot & Retiring `/tools` (Chapter 7)](#phase-6--entering-chroot--retiring-tools-chapter-7)
8. [Phase 7 — Building All 80 Final System Packages (Chapter 8)](#phase-7--building-all-80-final-system-packages-chapter-8)
9. [Phase 8 — Royal Linux System Configuration (Chapter 9)](#phase-8--royal-linux-system-configuration-chapter-9)
10. [Phase 9 — Linux Kernel 7.1.8 & GRUB-2.14 Bootloader (Chapter 10)](#phase-9--linux-kernel-718--grub-214-bootloader-chapter-10)
11. [Phase 10 — Disk Cloning & Standalone Boot in VMware (Chapter 11)](#phase-10--disk-cloning--standalone-boot-in-vmware-chapter-11)

---

## Phase 0 — Two-Disk VMware Workstation Pro Architecture

Rather than shrinking an existing partition or risking the host OS, we created a **two-disk build VM** (`LFS-Builder-Debian`) outside of OneDrive (`C:\VMs\LFS-Builder-Debian\`):

- **CPU & RAM:** 8 vCPUs (`MAKEFLAGS="-j8"`), 8192 MB RAM
- **Networking:** NAT with Intel `e1000` virtual NIC (built-in Linux driver, zero firmware needed)
- **Disk 1 (`Debian-Host.vmdk`, 30 GB, LSI Logic SCSI → `/dev/sda`):** Runs Debian 13 (Trixie) as a clean compiler host with `SSH server` enabled.
- **Disk 2 (`LFS-System.vmdk`, 50 GB, LSI Logic SCSI → `/dev/sdb`):** Dedicated blank drive exclusively for **Royal Linux**.

**Why two disks?** At the end of Chapter 10, `LFS-System.vmdk` contains its own MBR bootloader (`GRUB-2.14`), kernel (`Linux 7.1.8`), and root filesystem — so we simply clone it into a brand-new standalone VM (`Royal-Linux`) with zero dependency on Debian.

**Snapshot Safety Net:** Throughout the build we saved **5 VMware Workstation snapshots** (`01-clean-host-ready`, `02-after-ch5-ch6-temp-tools`, `03-after-ch7-chroot-tools`, `04-after-ch8-final-system`, `05-ready-to-boot`) so any mistake could be rolled back in seconds.

---

## Phase 1 — Host Preparation & Verification (Chapter 2)

**Script:** [`scripts/00-host-prep.sh`](../scripts/00-host-prep.sh)

1. Installed 113 host build dependencies on Debian 13 (`build-essential`, `bison`, `gawk`, `m4`, `texinfo`, `patch`, `python3`, `wget`, `xz-utils`, etc.).
2. **Real-world fix #1 (`/bin/sh` symlink):** Debian links `/bin/sh -> /usr/bin/dash` by default, which breaks several Autotools and Glibc build scripts that rely on Bash features. Our script automatically switched `/bin/sh -> /usr/bin/bash`.
3. Verified all LFS 13.1 host toolchain minimums:
   - `Bash 5.2.37`, `Binutils 2.44`, `Bison 3.8.2`, `Coreutils 9.7`, `Gawk 5.2.1`, `GCC/G++ 14.2.0`, `Make 4.4.1`, `Python 3.13.5`, `Texinfo 7.1.1`, `Linux Kernel 6.12.118`, plus a live `g++` compile/link test.

---

## Phase 2 — Disk Partitioning & Source Verification (Chapters 2–3)

**Scripts:** [`scripts/01-mount-lfs.sh`](../scripts/01-mount-lfs.sh), [`scripts/02-fetch-sources.sh`](../scripts/02-fetch-sources.sh)

1. Partitioned `/dev/sdb` (50 GB) with an MBR (`dos`) partition table:
   - `/dev/sdb1` — **2 GiB** Linux swap (`UUID=c88b2a89-99b1-4ad9-b113-0680b310efdb`, `PARTUUID=1e1be968-01`)
   - `/dev/sdb2` — **48 GiB** bootable `ext4` root labeled `LFS_ROOT` (`UUID=80be5b48-ab1b-447a-9479-921b70b7de48`, `PARTUUID=1e1be968-02`)
2. Mounted `/dev/sdb2` at `/mnt/lfs`, activated swap on `/dev/sdb1`, and created `/mnt/lfs/sources` with sticky permissions (`chmod 1777`).
3. **Real-world fix #2 (LFS 13.1 manifests & mirror fallback):**
   - Official LFS 13.1-systemd manifests live at `https://www.linuxfromscratch.org/lfs/view/13.1-systemd/{wget-list-systemd,md5sums}`.
   - When `astron.com` timed out for `file-5.48.tar.gz`, we fetched it from the official OSUOSL LFS package mirror (`https://ftp.osuosl.org/pub/lfs/lfs-packages/13.1/`).
4. Verified **all 94 / 94** source tarballs and patches (~628 MB) passed `md5sum -c md5sums`.

---

## Phase 3 — Isolated Build User & Directory Layout (Chapter 4)

**Scripts:** [`scripts/01-mount-lfs.sh`](../scripts/01-mount-lfs.sh), [`scripts/03-setup-lfs-user.sh`](../scripts/03-setup-lfs-user.sh)

1. Created the modern **`usr`-merged** limited directory layout inside `/mnt/lfs`:
   - Real directories: `/mnt/lfs/{etc,var,usr/bin,usr/lib,usr/sbin,lib64,tools}`
   - Top-level symlinks: `bin -> usr/bin`, `lib -> usr/lib`, `sbin -> usr/sbin`
2. Created an unprivileged **`lfs` user** who only owns directories inside `/mnt/lfs`, protecting the Debian host from accidental overwrites.
3. Configured a clean shell environment via `.bash_profile` (`exec env -i ... /bin/bash`) and `.bashrc`:
   - `LFS=/mnt/lfs`, `LC_ALL=POSIX`, `LFS_TGT=x86_64-lfs-linux-gnu`, `MAKEFLAGS=-j8`, `PATH=/mnt/lfs/tools/bin:/usr/bin`
   - Moved `/etc/bash.bashrc` → `/etc/bash.bashrc.NOUSE` to prevent Debian shell defaults from leaking into builds.
4. Saved **VMware Snapshot 1:** `01-clean-host-ready`.

---

## Phase 4 — Cross-Toolchain Bootstrap (Chapter 5)

**Script:** [`scripts/chapters/ch05-cross-toolchain.sh`](../scripts/chapters/ch05-cross-toolchain.sh)  
**Total Time:** **10m 48s** (648s)

Using `LFS_TGT=x86_64-lfs-linux-gnu` tricks Autotools/GCC into performing a **cross-compilation**, severing all links to Debian's `/usr/include` and `/usr/lib`:

| Step | Package | Time | SBU | Purpose |
| :--- | :--- | :---: | :---: | :--- |
| 5.2 | `Binutils-2.47` (Pass 1) | 53s | **1.00** | Cross-linker (`ld`) & assembler (`as`) — **1 SBU baseline** |
| 5.3 | `GCC-16.2.0` (Pass 1) | 388s | 7.32 | Cross-compiler targeting `x86_64-lfs-linux-gnu` + full `limits.h` |
| 5.4 | `Linux-7.1.8` API Headers | 14s | 0.26 | Sanitizes & installs kernel UAPI headers to `/mnt/lfs/usr/include` |
| 5.5 | `Glibc-2.44` | 139s | 2.62 | C standard library + FHS & upstream fixes patches |
| 5.6 | `Libstdc++` (GCC-16.2.0) | 54s | 1.02 | C++ standard library needed for GCC Pass 2 |

**Toolchain Sanity Check Passed:**
Compiling `int main(){}` with `x86_64-lfs-linux-gnu-gcc` and inspecting with `readelf -l a.out` confirmed:
- Program interpreter: `/lib64/ld-linux-x86-64.so.2` (resolved to `/mnt/lfs/usr/lib/ld-linux-x86-64.so.2`)
- C library: `/mnt/lfs/usr/lib/libc.so.6`
- Headers: `/mnt/lfs/usr/include`

---

## Phase 5 — Cross-Compiling 17 Temporary Tools (Chapter 6)

**Script:** [`scripts/chapters/ch06-temp-tools.sh`](../scripts/chapters/ch06-temp-tools.sh)  
**Total Time:** **17m 13s** (1033s)

Cross-compiled 17 core userspace utilities into `/mnt/lfs/usr` (`M4-1.4.21`, `Ncurses-6.6`, `Bash-5.3`, `Coreutils-9.11`, `Diffutils-3.12`, `File-5.48`, `Findutils-4.11.0`, `Gawk-5.4.1`, `Grep-3.12`, `Gzip-1.14`, `Make-4.4.1`, `Patch-2.8`, `Sed-4.10`, `Tar-1.35`, `Xz-5.8.3`, `Binutils-2.47 Pass 2`, and `GCC-16.2.0 Pass 2` at 604s / 11.40 SBU).

Saved **VMware Snapshot 2:** `02-after-ch5-ch6-temp-tools`.

---

## Phase 6 — Entering Chroot & Retiring `/tools` (Chapter 7)

**Scripts:** [`scripts/04-enter-chroot.sh`](../scripts/04-enter-chroot.sh), [`scripts/chapters/ch07-chroot-tools.sh`](../scripts/chapters/ch07-chroot-tools.sh)  
**Total Time:** **8m 55s** (535s)

1. Transferred ownership of `/mnt/lfs` to `root:root` and bind-mounted the virtual kernel filesystems (`/dev`, `/dev/pts`, `/proc`, `/sys`, `/run`, `/dev/shm`).
2. Entered **`chroot /mnt/lfs`** — cutting off the Debian host userspace completely.
3. Created the full Linux FHS hierarchy (`/boot`, `/home`, `/var`, `/opt`, `/usr/local`, `/tmp`) and essential `/etc/mtab`, `/etc/hosts`, `/etc/passwd`, and `/etc/group` (including all `systemd` service accounts).
4. Compiled **8 native temporary tools** inside chroot: `Gettext-1.0` (227s), `Bison-3.8.2` (31s), `Perl-5.44.0` (90s), `Zlib-1.3.2` (2s), `Mpdecimal-4.0.1` (6s), `Python-3.14.7` (89s), `Texinfo-7.3` (48s), `Util-linux-2.42.2` (42s).
5. **Retired `/tools` (`rm -rf /tools`)** — Royal Linux is now 100% self-hosted!
6. Saved **VMware Snapshot 3:** `03-after-ch7-chroot-tools`.

---

## Phase 7 — Building All 80 Final System Packages (Chapter 8)

To keep the 80-package build modular, readable, and resume-safe, we split Chapter 8 into three scripts:

| Part | Script | Packages | Time | Key Components Built |
| :--- | :--- | :---: | :---: | :--- |
| **Part 1** | [`ch08-part1-toolchain.sh`](../scripts/chapters/ch08-part1-toolchain.sh) | 1–30 | ~21m 12s | `Man-pages-6.18`, `Glibc-2.44` + locales + `tzdata2026c`, compression libs, `PCRE2`, `Tcl/Expect/DejaGNU`, `Ninja`, `Pkgconf`, final `Binutils-2.47`, `GMP/MPFR/MPC`, `Libxcrypt`, `Shadow`, and **Final Native `GCC-16.2.0`** (671s) |
| **Part 2** | [`ch08-part2-core-utils.sh`](../scripts/chapters/ch08-part2-core-utils.sh) | 31–59 | ~19m 06s | `Ncurses-6.6`, `Bash-5.3`, `Perl-5.44.0`, `OpenSSL-4.0.1` (108s), `Libelf`, `SQLite-3.53.4`, `Python-3.14.7` w/ PGO (257s), `Meson-1.12.0`, `Kmod-34.2`, `Coreutils-9.11` |
| **Part 3** | [`ch08-part3-system-boot.sh`](../scripts/chapters/ch08-part3-system-boot.sh) | 60–80 | ~11m 12s | `Groff-1.24.1`, **`GRUB-2.14`** BIOS+UEFI (95s), `IPRoute2-7.1.0`, `Kbd`, `Vim-9.2`, **`Systemd-261.2`** (82s), `D-Bus-1.16.2`, `Man-DB`, `Procps-ng`, `Util-linux`, `E2fsprogs` + Chapter 8.84 cleanup |

**All 80 / 80 packages compiled with zero errors** in **~51m 30s** total, and final native `GCC-16.2.0` passed its full dynamic linker & library sanity check (`/lib64/ld-linux-x86-64.so.2`, `/usr/lib/libc.so.6`, `/usr/include`).

Saved **VMware Snapshot 4:** `04-after-ch8-final-system`.

---

## Phase 8 — Royal Linux System Configuration (Chapter 9)

**Script:** [`scripts/chapters/ch09-10-config-kernel-grub.sh`](../scripts/chapters/ch09-10-config-kernel-grub.sh)

Configured all system runtime files for **Royal Linux**:
- **Networking:** [`configs/royal-linux/10-eth-dhcp.network`](../configs/royal-linux/10-eth-dhcp.network) (`systemd-networkd` DHCP on `en*`/`eth*`) + `systemd-resolved` symlink
- **Identity:** `/etc/hostname` (`royal-linux`), `/etc/hosts`, [`configs/royal-linux/os-release`](../configs/royal-linux/os-release), `/etc/lsb-release`, and a custom `/etc/issue` login banner
- **Environment:** `/etc/locale.conf` (`LANG=en_US.UTF-8`), `/etc/vconsole.conf`, `/etc/inputrc`, `/etc/shells`, colored `/etc/profile`, and `noclear.conf` on `getty@tty1` so boot output stays visible

---

## Phase 9 — Linux Kernel 7.1.8 & GRUB-2.14 Bootloader (Chapter 10)

**Script:** [`scripts/chapters/ch09-10-config-kernel-grub.sh`](../scripts/chapters/ch09-10-config-kernel-grub.sh)  
**Kernel Build Time:** **5m 34s** (334s)

1. **UUID-based `/etc/fstab` ([`configs/royal-linux/fstab`](../configs/royal-linux/fstab)):** Used filesystem UUIDs so root & swap mount reliably whether the drive is `/dev/sdb` (during build) or `/dev/sda` (standalone boot).
2. **Custom Linux Kernel 7.1.8 ([`configs/royal-linux/config-7.1.8`](../configs/royal-linux/config-7.1.8)):** Started from `make defconfig` and enabled every required **LFS 13.1 systemd**, **VMware Workstation Pro**, and **future BLFS GUI** driver **built-in (`=y`, no initramfs needed)**:
   - **Storage:** `CONFIG_FUSION=y`, `CONFIG_FUSION_SPI=y`, `CONFIG_SCSI_SPI_ATTRS=y`, `CONFIG_VMWARE_PVSCSI=y`, `CONFIG_SATA_AHCI=y`, `CONFIG_BLK_DEV_NVME=y`
   - **Filesystems:** `CONFIG_EXT4_FS=y`, `CONFIG_TMPFS_POSIX_ACL=y`, `CONFIG_VFAT_FS=y`
   - **Networking:** `CONFIG_E1000=y`, `CONFIG_E1000E=y`, `CONFIG_VMXNET3=y`, `CONFIG_PACKET=y`
   - **Graphics & Audio (BLFS-ready):** `CONFIG_DRM=y`, `CONFIG_DRM_VMWGFX=y`, `CONFIG_DRM_SIMPLEDRM=y`, `CONFIG_DRM_FBDEV_EMULATION=y`, `CONFIG_FRAMEBUFFER_CONSOLE=y`, `CONFIG_SND_HDA_INTEL=y`
   - **Systemd 261:** `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y`, `CONFIG_CGROUPS=y`, `CONFIG_MEMCG=y`, `CONFIG_PSI=y`, `CONFIG_AUTOFS_FS=y`, `CONFIG_BPF_SYSCALL=y`, `CONFIG_SECCOMP=y`
3. **GRUB-2.14 Bootloader ([`configs/royal-linux/grub.cfg`](../configs/royal-linux/grub.cfg)):**
   - Installed directly to `/dev/sdb` MBR (`grub-install /dev/sdb --target=i386-pc`).
   - Configured `insmod part_msdos`, `set root=(hd0,2)`, and kernel parameter `root=PARTUUID=1e1be968-02 ro` (natively parsed by the Linux kernel without an initramfs) plus a recovery shell entry (`init=/bin/bash`).

---

## Phase 10 — Disk Cloning & Standalone Boot in VMware (Chapter 11)

1. Exported all real configuration files from `/mnt/lfs` into `configs/royal-linux/`.
2. Unmounted all virtual kernel filesystems and `/mnt/lfs` cleanly using [`scripts/05-exit-chroot-cleanup.sh`](../scripts/05-exit-chroot-cleanup.sh) and saved **VMware Snapshot 5:** `05-ready-to-boot`.
3. Powered off `LFS-Builder-Debian` and flattened the finished LFS disk snapshot chain into a standalone single-file disk using `vmware-vdiskmanager.exe`:
   ```powershell
   vmware-vdiskmanager.exe -r "C:\VMs\LFS-Builder-Debian\LFS-System-000005.vmdk" -t 0 "C:\VMs\Royal-Linux\Royal-Linux.vmdk"
   ```
4. Created `C:\VMs\Royal-Linux\Royal-Linux.vmx` (8 vCPUs, 8 GB RAM, LSI Logic SCSI, Intel `e1000`, 3D acceleration enabled for future BLFS) and booted **Royal Linux 13.1-systemd** standalone!

**Result:** Clean first-try boot — every `systemd` unit green **`[ OK ]`**, swap & ext4 root active, 1000 Mbps Ethernet online, and logged into **`root@royal-linux:~#`**!
