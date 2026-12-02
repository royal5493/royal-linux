# LFS 13.1-systemd Build Journal

Use this lab notebook to record your progress, SBU timings, errors you debugged, and takeaways. Pushing updates to this file on GitHub turns your repo into a real engineering log!

---

## Machine & VM Specs

- **Host OS:** Windows (16 threads, 23 GB RAM)
- **Hypervisor:** VMware Workstation Pro
- **Build VM:** Debian amd64 (8 vCPUs, 8 GB RAM, 30 GB Host + 50 GB LFS Disk)
- **LFS Book Version:** 13.1-systemd
- **1 SBU Measured Time:** `53 seconds` *(Binutils-2.47 Pass 1 with `MAKEFLAGS="-j8"`)*

---

## Phase Log

### Phase 0–1: VM Setup & Host System Prep (Chapters 2–4)
- **Date:** 2026-12-02
- **VMware Snapshot Taken:** `01-clean-host-ready`
- **Host Check Result:** All LFS 13.1 prerequisites passed (`Bash 5.2.37`, `Binutils 2.44`, `Bison 3.8.2`, `Coreutils 9.7`, `Gawk 5.2.1`, `GCC/G++ 14.2.0`, `Make 4.4.1`, `Python 3.13.5`, `Linux Kernel 6.12.118`, `/bin/sh -> /usr/bin/bash`, `g++` compile test OK)
- **Partition Layout (`/dev/sdb` — 50 GB dedicated LFS disk):**
  - `/dev/sdb1` — 2 GB swap (`UUID=c88b2a89-99b1-4ad9-b113-0680b310efdb`)
  - `/dev/sdb2` — 48 GB ext4 `LFS_ROOT` (`UUID=80be5b48-ab1b-447a-9479-921b70b7de48`, mounted at `/mnt/lfs`)
- **Sources:** All **94 / 94** LFS 13.1-systemd tarballs & patches downloaded (~628 MB) and verified against `md5sums`
- **Notes / Issues Solved:**
  - Switched Debian's default `/bin/sh -> dash` to `/bin/bash`.
  - Official LFS 13.1-systemd manifests are hosted at `/lfs/view/13.1-systemd/`.
  - `astron.com` timed out for `file-5.48.tar.gz`; fetched cleanly from official OSUOSL LFS mirror (`https://ftp.osuosl.org/pub/lfs/lfs-packages/13.1/`).
  - Moved `/etc/bash.bashrc` to `/etc/bash.bashrc.NOUSE` to prevent host env leakage into the isolated `lfs` user.

---

### Phase 2: Cross-Toolchain (Chapter 5)
- **Date:** 2026-12-02
- **Total Wall Time:** 10m 48s (648s across 5 packages, `MAKEFLAGS="-j8"`)
- **Timings:**
  - `5.2 Binutils-2.47 (Pass 1)`: **53s** (1.00 SBU baseline)
  - `5.3 GCC-16.2.0 (Pass 1)`: **388s** (7.32 SBU)
  - `5.4 Linux-7.1.8 API Headers`: **14s** (0.26 SBU)
  - `5.5 Glibc-2.44`: **139s** (2.62 SBU)
  - `5.6 Libstdc++ (GCC-16.2.0)`: **54s** (1.02 SBU)
- **Glibc Sanity Check (`x86_64-lfs-linux-gnu-readelf -l a.out | grep ': /lib'`):** `[x] Passed` → `[Requesting program interpreter: /lib64/ld-linux-x86-64.so.2]`
- **Notes / What I Learned:**
  - GCC Pass 1 is compiled with `--target=x86_64-lfs-linux-gnu` and `--with-sysroot=/mnt/lfs` so all newly compiled libraries and headers stay isolated from the host Debian 13 OS.
  - Glibc-2.44 linked cleanly against `/mnt/lfs/usr/lib/libc.so.6` and `/mnt/lfs/usr/include` with zero host leakage.

---

### Phase 3: Temporary Tools & Chroot (Chapters 6–7)
- **Date:** 2026-12-02
- **VMware Snapshot Taken:** `02-after-ch5-ch6-temp-tools` *(after Ch. 6)*, `03-after-ch7-chroot-tools` *(after Ch. 7)*
- **Chapter 6 Build Total (17 packages):** **17m 13s** (1033s, `MAKEFLAGS="-j8"`)
  - Key timings: `Ncurses-6.6` (57s), `Bash-5.3` (28s), `Coreutils-9.11` (52s), `Binutils-2.47 Pass 2` (60s), `GCC-16.2.0 Pass 2` (604s / 11.40 SBU)
- **Chapter 7 Build Total (8 packages inside chroot):** **8m 55s** (535s, `MAKEFLAGS="-j8"`)
  - Timings: `Gettext-1.0` (227s), `Bison-3.8.2` (31s), `Perl-5.44.0` (90s), `Zlib-1.3.2` (2s), `Mpdecimal-4.0.1` (6s), `Python-3.14.7` (89s), `Texinfo-7.3` (48s), `Util-linux-2.42.2` (42s)
- **Notes / What I Learned:**
  - All 17 temporary userspace tools are cross-compiled into `/mnt/lfs/usr` using `x86_64-lfs-linux-gnu-gcc`, making `/mnt/lfs` a self-contained minimal Linux environment ready for `chroot`.
  - GCC-16.2.0 Pass 2 uses `target_configargs=gcc_cv_target_thread_file=posix` and `CXX_FOR_TARGET` so the temporary native compiler inside chroot builds cleanly.
  - Inside `chroot`, we created the Linux FHS directory hierarchy, `/etc/passwd`, `/etc/group`, and compiled 8 native tools — then deleted `/tools`, making LFS 100% self-hosted.

---

### Phase 4: Final System Build (Chapter 8)
- **Date:** 2026-12-02
- **VMware Snapshot Taken:** `04-after-ch8-final-system`
- **All 80 / 80 Packages Built Cleanly (Zero Errors, ~51m 30s Total, `MAKEFLAGS="-j8"`):**
  - **Part 1 (30 pkgs — Core Base & Final Toolchain, ~21m 12s):** `Glibc-2.44` (156s), `Binutils-2.47` (82s), `GMP/MPFR/MPC` (48s), `Shadow-4.20.2` (14s), **Final `GCC-16.2.0`** (671s / 12.66 SBU)
  - **Part 2 (29 pkgs — Core Libraries & Utilities, ~19m 06s):** `Gettext-1.0` (248s), `Perl-5.44.0` (87s), `OpenSSL-4.0.1` (108s), `SQLite-3.53.4` (50s), `Python-3.14.7` (257s w/ PGO), `Coreutils-9.11` (85s)
  - **Part 3 (21 pkgs — System, Boot & Cleanup, ~11m 12s):** `Groff-1.24.1` (78s), **`GRUB-2.14`** BIOS+UEFI (95s), `Vim-9.2.1025` (32s), **`Systemd-261.2`** (82s), `D-Bus-1.16.2` (8s), `Util-linux-2.42.2` (37s), `E2fsprogs-1.47.4` (23s)
- **Final Native GCC Sanity Check:** `[x] Passed` → `[Requesting program interpreter: /lib64/ld-linux-x86-64.so.2]`, `/usr/lib/libc.so.6`, `/usr/include`
- **Notes / Issues Solved:**
  - Updated `scripts/04-enter-chroot.sh` to skip `/mnt/lfs/tools` cleanly once retired after Chapter 7.
  - Applied LFS 13.1 C23/GCC-16 fixes (`gmp` configure sed, `libxcrypt` const sed, `Python-3.14.7-openssl_4-1.patch`, `grub` `--image-base` configure sed).

---

### Phase 5: System Configuration, Kernel & Bootloader (Chapters 9–11)
- **Date:** 2026-12-02
- **Distro Name / Hostname:** **Royal Linux** (`royal-linux`)
- **Kernel Version Compiled:** **Linux 7.1.8** (`vmlinuz-7.1.8-royal-linux`, 16 MB, compiled in **334s / 5m 34s**)
- **Key Kernel Drivers Built-In (`=y`) for VMware + Future BLFS GUI:**
  - LSI Logic Fusion MPT SPI SCSI (`CONFIG_FUSION=y`, `CONFIG_FUSION_SPI=y`, `CONFIG_SCSI_SPI_ATTRS=y`) & VMware PVSCSI (`CONFIG_VMWARE_PVSCSI=y`)
  - SATA AHCI (`CONFIG_ATA=y`, `CONFIG_SATA_AHCI=y`) & NVMe (`CONFIG_BLK_DEV_NVME=y`)
  - Networking: Intel E1000/E1000E (`CONFIG_E1000=y`) & VMXNET3 (`CONFIG_VMXNET3=y`) + `systemd-networkd` DHCP
  - Graphics (BLFS GUI ready): VMware SVGA2 DRM (`CONFIG_DRM=y`, `CONFIG_DRM_VMWGFX=y`, `CONFIG_DRM_FBDEV_EMULATION=y`, `CONFIG_FRAMEBUFFER_CONSOLE=y`)
  - Filesystems & Systemd: `CONFIG_EXT4_FS=y`, `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y`, `CONFIG_CGROUPS=y`, `CONFIG_MEMCG=y`, `CONFIG_PSI=y`
- **Bootloader:** **GRUB-2.14** installed to `/dev/sdb` MBR (`i386-pc`) with `root=PARTUUID=1e1be968-02`
- **VMware Snapshot Taken:** `05-ready-to-boot`
- **Standalone VM:** `C:\VMs\Royal-Linux\Royal-Linux.vmx` (cloned from `LFS-System.vmdk` so `LFS-Builder-Debian` stays intact for BLFS)
- **First Standalone Boot Date:** 2026-12-02
