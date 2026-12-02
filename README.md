# Royal Linux — Linux From Scratch (LFS 13.1-systemd)

**Royal Linux** is a custom, from-source Linux operating system built end-to-end following **Linux From Scratch (LFS 13.1-systemd)** inside **VMware Workstation Pro** — from bare cross-toolchain (`Binutils-2.47`, `GCC-16.2.0`, `Glibc-2.44`) through all 80 final userspace packages (`Systemd-261.2`, `OpenSSL-4.0.1`, `Python-3.14.7`, `GRUB-2.14`) to a custom-configured **Linux Kernel 7.1.8** booting standalone.

> **Official Reference Book:** [Linux From Scratch 13.1-systemd](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/)

---

## Standalone Boot Proof (VMware Workstation Pro)

![Royal Linux 13.1-systemd booting Linux 7.1.8 standalone in VMware Workstation Pro](docs/assets/royal-linux-boot.png)

*Clean first-try standalone boot of **Royal Linux 13.1-systemd** (`Linux 7.1.8 x86_64`) with zero failed `systemd` units, UUID swap & ext4 root, and `e1000` 1000 Mbps Ethernet online.*

---

## Architecture Overview

Building Linux from scratch happens in **five isolated stages** so the final OS has zero runtime dependencies on the host Linux distribution:

```mermaid
flowchart LR
    A["1. Host VM<br/>(Debian on VMware)"] --> B["2. Cross-Toolchain<br/>(Ch. 5: x86_64-lfs-linux-gnu)"]
    B --> C["3. Temp Tools<br/>(Ch. 6: Cross-compiled userspace)"]
    C --> D["4. Chroot Final Build<br/>(Ch. 7-8: ~80 native packages)"]
    D --> E["5. Kernel + GRUB<br/>(Ch. 9-11: Standalone Bootable OS)"]
```

---

## Build Environment

| Component | Configuration |
| :--- | :--- |
| **Target LFS Version** | LFS 13.1 (`systemd`) |
| **Target Architecture** | `x86_64` (`x86_64-lfs-linux-gnu`) |
| **Hypervisor** | VMware Workstation Pro (Windows Host) |
| **Host Build OS** | Debian 12/13 (amd64) |
| **VM Allocation** | 8 vCPUs, 8–10 GB RAM |
| **Storage Layout** | Disk 1: 30 GB (Host OS) · Disk 2: 50 GB (Dedicated LFS Disk) |

---

## Repository Structure

```text
linux-from-scratch/
├── README.md                        # Project overview & build progress tracker
├── .gitattributes                   # Enforces LF line endings for all .sh scripts
├── .gitignore                       # Excludes tarballs, VM disks, and build artifacts
├── docs/
│   ├── 01-vmware-setup.md           # Click-by-click VMware Workstation Pro two-disk VM guide
│   ├── 02-architecture-explained.md # Deep dive: cross-compilation, usr-merge, chroot & boot chain
│   └── BUILD_JOURNAL.md             # Chapter-by-chapter lab notes, SBU timings & troubleshooting log
├── scripts/
│   ├── 00-host-prep.sh              # Installs host build deps, fixes /bin/sh -> bash, checks versions
│   ├── 01-mount-lfs.sh              # Mounts LFS disk & creates Chapter 4 limited directory layout
│   ├── 02-fetch-sources.sh          # Downloads LFS 13.1-systemd sources & verifies MD5 checksums
│   ├── 03-setup-lfs-user.sh         # Creates isolated 'lfs' build user & clean shell environment
│   ├── 04-enter-chroot.sh           # Mounts virtual kernel filesystems (/dev,/proc,/sys) & chroots
│   └── 05-exit-chroot-cleanup.sh    # Cleanly unmounts virtual filesystems before snapshot/reboot
└── configs/
    ├── os-release.template          # Custom Linux distro identity (/etc/os-release)
    ├── fstab.template               # Filesystem mount table template (/etc/fstab)
    └── grub.cfg.template            # GRUB bootloader configuration template
```

---

## Build Progress Checklist

- [x] **Phase 0:** Set up two-disk Debian 13 VM in VMware Workstation Pro ([docs/01-vmware-setup.md](docs/01-vmware-setup.md))
- [x] **Phase 1 (Ch. 2):** Run `scripts/00-host-prep.sh` & verify all host toolchain versions pass (GCC 14.2.0, Binutils 2.44, Kernel 6.12.118)
- [x] **Phase 2 (Ch. 2–3):** Partition `/dev/sdb`, mount `$LFS`, fetch & verify all 94 source tarballs (MD5 OK)
- [x] **Phase 3 (Ch. 4):** Create `lfs` user, isolated build environment (`LFS_TGT=x86_64-lfs-linux-gnu`), and VMware snapshot `01-clean-host-ready`
- [x] **Phase 4 (Ch. 5):** Build Cross-Toolchain (Binutils-2.47, GCC-16.2.0 Pass 1, Linux-7.1.8 Headers, Glibc-2.44, Libstdc++ — 1 SBU = 53s, sanity check passed!)
- [x] **Phase 5 (Ch. 6):** Cross-compile 17 temporary tools (M4-1.4.21 through GCC-16.2.0 Pass 2 — 17m 13s, snapshot `02-after-ch5-ch6-temp-tools`)
- [x] **Phase 6 (Ch. 7):** Enter `chroot` via `scripts/04-enter-chroot.sh`, build 8 native temporary tools (8m 55s), retire `/tools`, snapshot `03-after-ch7-chroot-tools`
- [x] **Phase 7 (Ch. 8):** Build all 80 final system packages (Parts 1–3: Glibc-2.44, GCC-16.2.0, OpenSSL-4.0.1, Python-3.14.7, GRUB-2.14, Systemd-261.2 — ~51m total, snapshot `04-after-ch8-final-system`)
- [x] **Phase 8 (Ch. 9):** Configure `systemd-networkd` DHCP, hostname `royal-linux`, locale, console, and **Royal Linux** `/etc/os-release`
- [x] **Phase 9 (Ch. 10–11):** Compile **Linux Kernel 7.1.8** (5m 34s), install **GRUB-2.14**, export real configs to `configs/royal-linux/`, and boot **Royal Linux** standalone in VMware!

---

## Quick Start (Inside Your Debian VM)

Once your Debian VM is running in VMware Workstation Pro (see [docs/01-vmware-setup.md](docs/01-vmware-setup.md)):

```bash
# 1. Clone this repository inside your VM
git clone https://github.com/royal5493/linux-from-scratch.git
cd linux-from-scratch

# 2. Prepare host packages and verify LFS 13.1 prerequisites
sudo bash scripts/00-host-prep.sh

# 3. After partitioning /dev/sdb (see docs/01-vmware-setup.md), mount & initialize $LFS
sudo bash scripts/01-mount-lfs.sh /dev/sdb2

# 4. Download & verify all LFS 13.1-systemd source packages
sudo bash scripts/02-fetch-sources.sh

# 5. Create the isolated 'lfs' user and shell profile
sudo bash scripts/03-setup-lfs-user.sh
```

---

## Why Tarballs & Disks Are Not Committed

To keep this repository clean, fast, and reproducible, `.gitignore` excludes upstream source archives (`sources/*.tar.*`), compiled binaries, and VMware virtual disks (`*.vmdk`). Anyone can reproduce the exact build by cloning this repo and running `scripts/02-fetch-sources.sh`.

## License

Scripts and documentation in this repository are licensed under the [MIT License](LICENSE). All upstream packages retain their respective open-source licenses.
