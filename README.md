# Royal Linux — Linux From Scratch (LFS 13.1-systemd)

**Royal Linux** is a custom, from-source 64-bit Linux operating system built end-to-end following **Linux From Scratch (LFS 13.1-systemd)** inside **VMware Workstation Pro** — from bare cross-toolchain (`Binutils-2.47`, `GCC-16.2.0`, `Glibc-2.44`) through **110 compiled packages** (`Systemd-261.2`, `OpenSSL-4.0.1`, `Python-3.14.7`, `GRUB-2.14`) to a custom-configured **Linux Kernel 7.1.8** booting completely standalone.

> **Official Reference Book:** [Linux From Scratch 13.1-systemd](https://www.linuxfromscratch.org/lfs/view/13.1-systemd/)  
> **Deep-Dive Build Story:** [Complete End-to-End Walkthrough (Phases 0–10)](docs/03-complete-build-walkthrough.md)  
> **Ready-to-Boot Downloads:** [GitHub Release v1.0.0](https://github.com/royal5493/royal-linux/releases/tag/v1.0.0)

---

## Download & Try Royal Linux (No Compiling Needed!)

Want to boot **Royal Linux 13.1-systemd** right now without building 110 packages from source? Grab the pre-built binary release from **[Releases → v1.0.0](https://github.com/royal5493/royal-linux/releases/tag/v1.0.0)**:

| Release Asset | Size | Best For |
| :--- | :---: | :--- |
| **`Royal-Linux-13.1-VMware.zip`** | ~1.22 GB | **VMware Workstation Pro / Player**, VirtualBox, or QEMU — unzip and open `Royal-Linux.vmx`! |
| **`royal-linux-13.1-rootfs-x86_64.tar.xz`** | ~718 MB | Complete OS root filesystem + kernel (`vmlinuz-7.1.8-royal-linux`) for chroot, Docker, or bare metal |
| **`SHA256SUMS.txt`** | <1 KB | Cryptographic SHA-256 checksums for verifying downloads |

### Quick Boot in VMware Workstation Pro / Player
1. Download and unzip **`Royal-Linux-13.1-VMware.zip`**.
2. Open **VMware Workstation Pro** (or Player) → **File → Open...** → select **`Royal-Linux.vmx`**.
3. Click **Power on this virtual machine** *(if prompted "Did you move or copy this VM?", choose **"I Copied It"**)*.
4. Log in with **`root`** / **`lfs`** (change anytime with `passwd`).

### Boot with QEMU (Linux / Windows / macOS)
```bash
qemu-system-x86_64 -m 2048 -smp 4 -hda Royal-Linux-13.1-VMware/Royal-Linux.vmdk
```

---

## Standalone Boot & Login Proof (VMware Workstation Pro)

### 1. First-Try Clean Systemd Boot (`Linux 7.1.8 x86_64`)
![Royal Linux 13.1-systemd booting Linux 7.1.8 standalone in VMware Workstation Pro](docs/assets/royal-linux-boot.png)

### 2. Logged Into `root@royal-linux:~#`
![Logged into Royal Linux 13.1-systemd standalone VM](docs/assets/royal-linux-login.png)

*Zero failed `systemd` units · UUID swap & ext4 root mounted · Intel `e1000` 1000 Mbps Ethernet online · Booting standalone from its own 50 GB `Royal-Linux.vmdk` with no host OS attached.*

---

## Build Architecture

Building Linux from scratch happens in **five isolated stages** so the final OS has zero runtime dependencies on the host Debian distribution:

```mermaid
flowchart LR
    A["1. Host VM<br/>(Debian 13 on VMware)"] --> B["2. Cross-Toolchain<br/>(Ch. 5: x86_64-lfs-linux-gnu)"]
    B --> C["3. Temp Tools<br/>(Ch. 6: 17 cross-compiled pkgs)"]
    C --> D["4. Chroot Final Build<br/>(Ch. 7-8: 88 native packages)"]
    D --> E["5. Kernel 7.1.8 + GRUB<br/>(Ch. 9-11: Royal Linux Standalone)"]
```

---

## Build Summary & Measured Benchmarks

Built with `MAKEFLAGS="-j8"` on an 8-vCPU / 8 GB RAM VMware Workstation Pro VM (`1 SBU = 53 seconds` measured on `Binutils-2.47 Pass 1`):

| Stage | Chapter(s) | Packages | Wall Time | Key Outputs |
| :--- | :---: | :---: | :---: | :--- |
| **Host Prep & Sources** | Ch. 2–4 | 94 tarballs | ~25m | Host verified (`GCC 14.2`, `Kernel 6.12`), `/dev/sdb` partitioned, 94/94 MD5 OK, snapshot `01` |
| **Cross-Toolchain** | Ch. 5 | 5 | **10m 48s** | `Binutils-2.47` (53s), `GCC-16.2.0` (388s), `Linux-7.1.8` headers, `Glibc-2.44` (139s), `Libstdc++` |
| **Temporary Tools** | Ch. 6 | 17 | **17m 13s** | `Bash-5.3`, `Coreutils-9.11`, `Make-4.4.1`, `Binutils P2`, `GCC-16.2.0 P2` (604s), snapshot `02` |
| **Chroot Tools** | Ch. 7 | 8 | **8m 55s** | Entered `chroot`, built `Gettext`, `Perl`, `Python-3.14.7`, `Util-linux`, retired `/tools`, snapshot `03` |
| **Final System (Part 1)** | Ch. 8 (1–30) | 30 | **21m 12s** | Final `Glibc-2.44` + locales + `tzdata2026c`, `Binutils-2.47`, `Shadow`, **Final `GCC-16.2.0`** (671s) |
| **Final System (Part 2)** | Ch. 8 (31–59) | 29 | **19m 06s** | `Bash-5.3`, `Perl-5.44.0`, `OpenSSL-4.0.1`, `SQLite`, `Python-3.14.7` (PGO), `Meson`, `Coreutils` |
| **Final System (Part 3)** | Ch. 8 (60–80) | 21 | **11m 12s** | **`GRUB-2.14`** (BIOS+UEFI), `Vim-9.2`, **`Systemd-261.2`**, `D-Bus`, `E2fsprogs`, snapshot `04` |
| **Config, Kernel & GRUB** | Ch. 9–11 | Kernel + GRUB | **5m 34s** | **Royal Linux** branding, **Linux Kernel 7.1.8** (16 MB), GRUB installed to MBR, snapshot `05`, standalone boot! |
| **Total Compile Time** | **Ch. 5–10** | **110 + Kernel** | **~1h 34m** | **Zero build failures across the entire OS!** |

---

## Complete File-by-File Repository Guide

### Documentation (`docs/`)
| File | What It Explains |
| :--- | :--- |
| [docs/01-vmware-setup.md](docs/01-vmware-setup.md) | Step-by-step VMware Workstation Pro two-disk VM setup (`30 GB` Debian host + `50 GB` LFS disk), SSH workflow, and snapshot checkpoints |
| [docs/02-architecture-explained.md](docs/02-architecture-explained.md) | Deep dive into *why* LFS works: 2-stage cross-compilation, `LFS_TGT`, `usr`-merge, `chroot` virtual kernel filesystems, and the BIOS → GRUB → Kernel → `systemd` boot chain |
| [docs/03-complete-build-walkthrough.md](docs/03-complete-build-walkthrough.md) | Full end-to-end story of building **Royal Linux**, every command & driver decision, and real issues solved along the way |
| [docs/BUILD_JOURNAL.md](docs/BUILD_JOURNAL.md) | Lab notebook with real UUIDs, SBU timings, sanity-check outputs, and VMware kernel config flags |
| `docs/assets/` | Standalone VMware boot proof ([`royal-linux-boot.png`](docs/assets/royal-linux-boot.png)) and logged-in shell proof ([`royal-linux-login.png`](docs/assets/royal-linux-login.png)) |

### Automation & Reproducible Build Scripts (`scripts/`)
| Script | Phase | What It Does |
| :--- | :---: | :--- |
| [scripts/00-host-prep.sh](scripts/00-host-prep.sh) | Ch. 2 | Installs Debian build deps, switches `/bin/sh` from `dash` → `bash`, verifies all LFS 13.1 minimum versions + `g++` test |
| [scripts/01-mount-lfs.sh](scripts/01-mount-lfs.sh) | Ch. 2 & 4 | Safely mounts `/dev/sdb2` → `/mnt/lfs`, enables swap, and creates the Chapter 4 `usr`-merged layout |
| [scripts/02-fetch-sources.sh](scripts/02-fetch-sources.sh) | Ch. 3 | Fetches official LFS 13.1-systemd `wget-list-systemd` & `md5sums`, downloads all 94 tarballs/patches, and verifies MD5 checksums |
| [scripts/03-setup-lfs-user.sh](scripts/03-setup-lfs-user.sh) | Ch. 4 | Creates isolated `lfs` build user, sets directory ownership, and writes clean `.bash_profile` / `.bashrc` |
| [scripts/04-enter-chroot.sh](scripts/04-enter-chroot.sh) | Ch. 7+ | Idempotently mounts `/dev`, `/dev/pts`, `/proc`, `/sys`, `/run`, `/dev/shm` and enters `chroot` (interactive or script runner) |
| [scripts/05-exit-chroot-cleanup.sh](scripts/05-exit-chroot-cleanup.sh) | Ch. 7–11 | Safely unmounts virtual kernel filesystems in reverse order (and optionally `/mnt/lfs`) before VM snapshot/shutdown |
| [scripts/chapters/ch05-cross-toolchain.sh](scripts/chapters/ch05-cross-toolchain.sh) | Ch. 5 | Builds `Binutils-2.47 P1`, `GCC-16.2.0 P1`, `Linux-7.1.8` headers, `Glibc-2.44` (+ sanity check), `Libstdc++` |
| [scripts/chapters/ch06-temp-tools.sh](scripts/chapters/ch06-temp-tools.sh) | Ch. 6 | Cross-compiles all 17 temporary tools (`M4-1.4.21` → `GCC-16.2.0 Pass 2`) with resume markers |
| [scripts/chapters/ch07-chroot-tools.sh](scripts/chapters/ch07-chroot-tools.sh) | Ch. 7 | Creates FHS dirs, `/etc/passwd`, `/etc/group`, builds 8 native chroot tools, and retires `/tools` |
| [scripts/chapters/ch08-part1-toolchain.sh](scripts/chapters/ch08-part1-toolchain.sh) | Ch. 8 | Builds Packages 1–30 (Base OS + Final `Glibc-2.44`, `Binutils-2.47`, `GCC-16.2.0` + sanity check) |
| [scripts/chapters/ch08-part2-core-utils.sh](scripts/chapters/ch08-part2-core-utils.sh) | Ch. 8 | Builds Packages 31–59 (`Ncurses`, `Bash`, `Perl`, `OpenSSL-4.0.1`, `SQLite`, `Python-3.14.7`, `Meson`, `Coreutils`) |
| [scripts/chapters/ch08-part3-system-boot.sh](scripts/chapters/ch08-part3-system-boot.sh) | Ch. 8 | Builds Packages 60–80 (`GRUB-2.14`, `IPRoute2`, `Vim`, `Systemd-261.2`, `D-Bus`, `Util-linux`, `E2fsprogs`) + cleanup |
| [scripts/chapters/ch09-10-config-kernel-grub.sh](scripts/chapters/ch09-10-config-kernel-grub.sh) | Ch. 9–10 | Applies **Royal Linux** `systemd` configs, builds **Linux Kernel 7.1.8** with VMware/GUI drivers, installs **GRUB-2.14** |

### Exported Live System Configurations (`configs/royal-linux/`)
| File | Description |
| :--- | :--- |
| [configs/royal-linux/config-7.1.8](configs/royal-linux/config-7.1.8) | Exact compiled **Linux 7.1.8** `.config` (LSI Logic SCSI, AHCI, NVMe, `e1000`, `vmxnet3`, `vmwgfx` DRM, `ext4`, `systemd` cgroups) |
| [configs/royal-linux/os-release](configs/royal-linux/os-release) | Royal Linux OS identification file (`/etc/os-release`) |
| [configs/royal-linux/fstab](configs/royal-linux/fstab) | UUID-based mount table (`/etc/fstab`) |
| [configs/royal-linux/grub.cfg](configs/royal-linux/grub.cfg) | GRUB-2.14 boot menu with `PARTUUID` root and recovery shell entry |
| [configs/royal-linux/10-eth-dhcp.network](configs/royal-linux/10-eth-dhcp.network) | `systemd-networkd` automatic DHCP Ethernet configuration |

---

## Reproducing This Build

```bash
# Inside a two-disk Debian 13 VM (/dev/sda = Host, /dev/sdb = 50 GB blank LFS disk):
git clone https://github.com/royal5493/royal-linux.git
cd royal-linux

# Chapters 2–4: Host prep, mount /dev/sdb, download sources, setup 'lfs' user
sudo bash scripts/00-host-prep.sh
# (Partition & format /dev/sdb1 swap + /dev/sdb2 ext4 — see docs/01-vmware-setup.md)
sudo bash scripts/01-mount-lfs.sh /dev/sdb2 /dev/sdb1
sudo bash scripts/02-fetch-sources.sh
sudo bash scripts/03-setup-lfs-user.sh

# Chapters 5–6: Cross-toolchain & temporary tools (as 'lfs' user)
sudo -u lfs env -i HOME=/home/lfs TERM=xterm-256color bash -c 'source /home/lfs/.bashrc && bash scripts/chapters/ch05-cross-toolchain.sh'
sudo -u lfs env -i HOME=/home/lfs TERM=xterm-256color bash -c 'source /home/lfs/.bashrc && bash scripts/chapters/ch06-temp-tools.sh'

# Chapters 7–10: Enter chroot, build final 80 packages, kernel 7.1.8 & GRUB
sudo mkdir -p /mnt/lfs/root
sudo install -m 755 scripts/chapters/ch07-*.sh scripts/chapters/ch08-*.sh scripts/chapters/ch09-*.sh /mnt/lfs/root/
sudo bash scripts/04-enter-chroot.sh "bash /root/ch07-chroot-tools.sh"
sudo bash scripts/04-enter-chroot.sh "bash /root/ch08-part1-toolchain.sh"
sudo bash scripts/04-enter-chroot.sh "bash /root/ch08-part2-core-utils.sh"
sudo bash scripts/04-enter-chroot.sh "bash /root/ch08-part3-system-boot.sh"
sudo bash scripts/04-enter-chroot.sh "bash /root/ch09-10-config-kernel-grub.sh"
sudo bash scripts/05-exit-chroot-cleanup.sh --unmount-root
```

---

## Roadmap — What's Next!

- [x] **Base OS (`royal-linux`):** Complete LFS 13.1-systemd + Linux 7.1.8 booting standalone in VMware Workstation Pro
- [ ] **Phase 2 (`royal-linux-desktop` — upcoming repo):** Beyond Linux From Scratch (**BLFS**) on top of Royal Linux — OpenSSH, `sudo`, `git`, `curl`, Mesa / Xorg, and a full **Graphical Desktop Environment**!

---

## Why Tarballs & VM Disks Are Not Committed

`.gitignore` excludes upstream archives (`*.tar.*`, `*.patch`), compiler build logs, and VMware virtual disks (`*.vmdk`). Anyone can reproduce the exact **Royal Linux** build cleanly using the scripts and exported configs in this repository.

## License

Scripts and documentation in this repository are licensed under the [MIT License](LICENSE). All upstream GNU/Linux packages retain their respective open-source licenses.
