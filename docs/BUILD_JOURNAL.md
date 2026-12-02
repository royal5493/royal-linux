# LFS 13.1-systemd Build Journal

Use this lab notebook to record your progress, SBU timings, errors you debugged, and takeaways. Pushing updates to this file on GitHub turns your repo into a real engineering log!

---

## Machine & VM Specs

- **Host OS:** Windows (16 threads, 23 GB RAM)
- **Hypervisor:** VMware Workstation Pro
- **Build VM:** Debian amd64 (8 vCPUs, 8 GB RAM, 30 GB Host + 50 GB LFS Disk)
- **LFS Book Version:** 13.1-systemd
- **1 SBU Measured Time:** `___ seconds` *(record after Binutils Pass 1)*

---

## Phase Log

### Phase 0–1: VM Setup & Host System Prep (Chapters 2–3)
- **Date:** YYYY-MM-DD
- **VMware Snapshot Taken:** `01-clean-host-ready`
- **Host Check Result:** *(paste summary of `00-host-prep.sh`)*
- **Partition Layout:**
  - `/dev/sdb1` — 2 GB swap
  - `/dev/sdb2` — 48 GB ext4 (`/mnt/lfs`)
- **Notes / Issues Solved:**
  - ...

---

### Phase 2: Cross-Toolchain (Chapter 5)
- **Date:** YYYY-MM-DD
- **Binutils Pass 1 Time (1 SBU):** `___`
- **GCC Pass 1 Time:** `___`
- **Glibc Sanity Check (`readelf -l a.out | grep ld-linux`):** `[ ] Passed`
- **Notes / What I Learned:**
  - ...

---

### Phase 3: Temporary Tools & Chroot (Chapters 6–7)
- **Date:** YYYY-MM-DD
- **VMware Snapshot Taken:** `02-after-ch5-ch6-temp-tools`, `03-after-ch7-chroot-tools`
- **Notes / Issues Solved:**
  - ...

---

### Phase 4: Final System Build (Chapter 8)
- **Date:** YYYY-MM-DD
- **VMware Snapshot Taken:** `04-after-ch8-final-system`
- **Critical Test Suite Results:**
  - Glibc:
  - Binutils:
  - GCC:
- **Notes / Issues Solved:**
  - ...

---

### Phase 5: System Configuration, Kernel & Bootloader (Chapters 9–11)
- **Date:** YYYY-MM-DD
- **Kernel Version Compiled:** `6.x.y`
- **Key Kernel Drivers Enabled for VMware:**
  - Fusion MPT / LSI Logic SCSI (`CONFIG_FUSION`, `CONFIG_FUSION_SPI`, `CONFIG_SCSI_LOWLEVEL`)
  - SATA AHCI (`CONFIG_ATA`, `CONFIG_SATA_AHCI`)
  - VMware Paravirtual SCSI (`CONFIG_VMWARE_PVSCSI`) & VMXNET3 / E1000 (`CONFIG_E1000`, `CONFIG_VMXNET3`)
  - Ext4 filesystem (`CONFIG_EXT4_FS=y`) — **built-in (`*`), NOT module (`M`)!**
  - Devtmpfs (`CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y`)
- **First Standalone Boot Date:** YYYY-MM-DD
- **Screenshot / `uname -a` Output:**
  ```text
  # Paste uname -a and cat /etc/os-release from your booted LFS VM here!
  ```
