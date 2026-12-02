# Phase 0: Setting Up Your Build VM in VMware Workstation Pro

Using **two separate virtual disks** in VMware Workstation Pro is the cleanest way to build Linux From Scratch:
- **Disk 1 (`30 GB`):** Runs your Debian host OS (used for compiling).
- **Disk 2 (`50 GB`):** Dedicated blank drive (`/dev/sdb`) where your custom Linux OS will live. At the end of LFS, you can attach Disk 2 to a brand-new VM and **boot your own Linux OS standalone**.

---

## Step 1: Download the Host Linux ISO

Download the latest **Debian netinst (`amd64`) ISO** from:
- https://www.debian.org/download

> **Why Debian?** It has a rock-solid toolchain, zero snap/daemon bloat, and minimal version-mismatch surprises with LFS 13.1.

---

## Step 2: Create the VM in VMware Workstation Pro

1. Open **VMware Workstation Pro** → **Create a New Virtual Machine** → choose **Custom (advanced)**.
2. **Guest Operating System:** Linux → **Debian 12.x 64-bit** (or Debian 13.x 64-bit if listed).
3. **Name & Location:** e.g. `LFS-Builder-Debian`.
4. **Firmware Type:** **BIOS** *(recommended for your first LFS build — classic BIOS + GRUB is simpler and less error-prone than UEFI; you can also do UEFI if you prefer)*.
5. **Processors:** `1` processor, `8` cores per processor (**8 total cores** — ideal for your 16-thread CPU).
6. **Memory (RAM):** `8192 MB` (8 GB) or `10240 MB` (10 GB).
7. **Network Type:** **NAT** (lets the VM access the internet AND lets you SSH in from Windows PowerShell!).
8. **I/O Controller:** LSI Logic (Recommended) or VMware Paravirtual.
9. **Virtual Disk Type:** **SATA** or **SCSI** *(avoid NVMe for your first LFS build so kernel disk drivers are guaranteed to be built-in without extra tweaks)*.
10. **Disk 1 (Host OS):** Create a new virtual disk → **30 GB**, split into multiple files or single file.

---

## Step 3: Add Disk 2 (Your Dedicated LFS Disk)

Before powering on the VM:

1. Click **Edit virtual machine settings** → **Add...** → **Hard Disk**.
2. Select **SATA** (or **SCSI**, matching Disk 1) → **Create a new virtual disk**.
3. Size: **50 GB** → save as `LFS-System.vmdk`.
4. Click **OK**.

You now have:
- `/dev/sda` → 30 GB (Debian Host)
- `/dev/sdb` → 50 GB (Your future Linux From Scratch OS!)

---

## Step 4: Install Debian on Disk 1 (`/dev/sda`)

1. Power on the VM with the Debian ISO attached.
2. During installation:
   - Choose **Guided - use entire disk** and make sure you pick **`sda` (30 GB)** — leave `sdb` (50 GB) untouched!
   - When asked for **Software selection**:
     - Uncheck desktop environments if you want a super-fast headless build VM (or keep Xfce/GNOME if you prefer a GUI).
     - **CHECK `SSH server`** and **`standard system utilities`**!
3. Finish install and reboot into Debian.

---

## Step 5: Connect from Windows Terminal via SSH (Pro Tip)

Working via SSH from Windows Terminal lets you easily copy/paste commands, scroll huge compiler logs, and keep multiple panes open:

Inside the Debian VM console, find its IP address:
```bash
ip -4 addr show
```

Then from **Windows PowerShell / Terminal**:
```powershell
ssh <your-debian-username>@<VM-IP-ADDRESS>
```

Install `sudo` and `git` if not already present (as `root` inside the VM):
```bash
su -
apt update && apt install -y sudo git curl
usermod -aG sudo <your-debian-username>
exit
```
*(Log out and back in for the `sudo` group to take effect.)*

---

## Step 6: Partition Disk 2 (`/dev/sdb`) for LFS

Verify which disk is your blank 50 GB drive:
```bash
lsblk
```
Confirm `/dev/sdb` is 50G and has **no partitions**.

Create a clean partition table using `fdisk`:
```bash
sudo fdisk /dev/sdb
```

Recommended BIOS/MBR layout (`o` for DOS label, or `g` for GPT with a 2 MB BIOS boot partition):

| Partition | Size | Type | Mount Point | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `/dev/sdb1` | `2 GB` | Linux swap (`82`) | `[SWAP]` | Swap space |
| `/dev/sdb2` | `48 GB` (rest) | Linux (`83`) | `/mnt/lfs` (`/`) | Root filesystem for LFS |

Inside `fdisk /dev/sdb`:
1. Press `o` (create empty DOS partition table)
2. Press `n` → `p` → `1` → Enter → `+2G` (swap partition)
3. Press `t` → `82` (mark partition 1 as Linux swap)
4. Press `n` → `p` → `2` → Enter → Enter (remaining ~48 GB for LFS root)
5. Press `a` → `2` (mark `/dev/sdb2` bootable)
6. Press `w` (write partition table and exit)

Format the partitions:
```bash
sudo mkswap /dev/sdb1
sudo mkfs -v -t ext4 /dev/sdb2
```

---

## Step 7: VMware Snapshots (Your Safety Net!)

In VMware Workstation Pro (**VM → Snapshot → Take Snapshot**), take a snapshot at these exact milestones so you can roll back in 5 seconds if anything breaks:

1. **`01-clean-host-ready`** — Right after `00-host-prep.sh`, partitioning, and downloading sources.
2. **`02-after-ch5-ch6-temp-tools`** — Right before entering `chroot` in Chapter 7.
3. **`03-after-ch7-chroot-tools`** — Right before starting Chapter 8 (the 80-package build).
4. **`04-after-ch8-final-system`** — Right after all Chapter 8 packages are compiled.
5. **`05-ready-to-boot`** — Right after kernel compilation and GRUB install.
