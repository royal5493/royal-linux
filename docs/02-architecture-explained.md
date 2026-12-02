# How Linux From Scratch Works Under the Hood

This guide explains **why** LFS is structured the way it is, so you learn the architecture as you build instead of just typing commands.

---

## 1. The Chicken-and-Egg Problem of Building an OS

To compile Linux programs (like `bash` or `coreutils`), you need a C compiler (`gcc`) and a C standard library (`glibc`).
But if you compile your new programs using the **host Debian's `gcc` and `glibc`**, your new binaries will accidentally link against Debian's libraries and paths — meaning they will break when booted standalone!

### The Solution: Two-Stage Bootstrapping (Cross-Compilation)

```text
Host Debian GCC (x86_64-pc-linux-gnu)
        │
        ▼  [Chapter 5: Build Cross-Toolchain]
Cross-GCC (x86_64-lfs-linux-gnu)  ──► Installed in $LFS/tools
        │
        ▼  [Chapter 5–6: Cross-Compile Glibc + Minimal Userspace]
Temporary LFS System in $LFS/usr  ──► Zero links to Host Debian!
        │
        ▼  [Chapter 7: chroot into $LFS]
Inside Chroot: "/" IS now $LFS!
        │
        ▼  [Chapter 8: Rebuild Everything Natively]
Final Clean LFS 13.1 OS (100% self-hosted!)
```

- **Why `LFS_TGT=x86_64-lfs-linux-gnu`?** Changing the vendor field from `pc` to `lfs` tricks Autotools/GCC into treating the build as a **cross-compilation**, forcing the compiler to ignore host `/usr/include` and `/usr/lib` completely.

---

## 2. Why the `usr`-Merged Directory Layout (Chapter 4)?

In modern Linux (and LFS 13.1), `/bin`, `/sbin`, and `/lib` are **symbolic links** to `/usr/bin`, `/usr/sbin`, and `/usr/lib`:

```text
$LFS/
├── bin   -> usr/bin
├── lib   -> usr/lib
├── lib64          (holds ld-linux-x86-64.so.2 dynamic linker)
├── sbin  -> usr/sbin
├── etc/           (system configuration files)
├── var/           (logs, variable runtime state)
├── usr/
│   ├── bin/       (all user & system executables)
│   ├── lib/       (all shared libraries)
│   └── sbin/      (admin executables)
├── tools/         (temporary cross-compiler — deleted at end of Ch. 7!)
└── sources/       (downloaded upstream tarballs)
```

---

## 3. What Actually Happens During `chroot` (Chapter 7)?

`chroot` ("change root") tells the running Linux kernel: *"For this process and its children, pretend `/mnt/lfs` is `/`."*

Before entering `chroot`, programs inside still need the running kernel to talk to devices, processes, and hardware. That's why `scripts/04-enter-chroot.sh` bind-mounts the **Virtual Kernel File Systems**:
- `/dev` — Device nodes (disk drives, terminals, `/dev/null`, `/dev/random`)
- `/dev/pts` — Pseudo-terminals (needed for interactive shells and test suites)
- `/proc` — Live kernel & process info (used by `ps`, `top`, compilers)
- `/sys` — Kernel hardware & device hierarchy (`sysfs`)
- `/run` — Temporary in-memory runtime files (`tmpfs`)

---

## 4. The Linux Boot Chain (Chapters 9–11)

When you detach your finished `LFS-System.vmdk` and boot it in a new VMware VM, here is the exact chain of events from power-on to login prompt:

```text
[1] VMware BIOS / UEFI Firmware
        │  Reads boot sector (MBR / ESP)
        ▼
[2] GRUB Bootloader (/boot/grub/grub.cfg)
        │  Loads compressed kernel image into RAM
        ▼
[3] Linux Kernel (/boot/vmlinuz-*-lfs-13.1-systemd)
        │  Initializes CPU, RAM, SATA/SCSI drivers, mounts root=/dev/sda2
        ▼
[4] PID 1: /sbin/init -> /lib/systemd/systemd
        │  Mounts /etc/fstab, brings up networking, spawns getty
        ▼
[5] Login Prompt: "Welcome to <Your-LFS-Distro>!"
```

---

## 5. Key Terms You'll See in the LFS Book

- **SBU (Standard Build Unit):** The time it takes to compile the very first package (`Binutils Pass 1`) on your machine. Every other package's compile time is estimated in multiples of 1 SBU (e.g., `GCC` ≈ 12 SBUs). With 8 cores on your machine, 1 SBU is typically ~45–75 seconds!
- **Dynamic Linker (`ld-linux-x86-64.so.2`):** The tiny ELF loader baked into every dynamically linked binary that loads `.so` shared libraries at runtime. Verifying binaries point to `/lib64/ld-linux-x86-64.so.2` (not host paths) is how LFS proves toolchain sanity.
- **Test Suites:** Chapter 8 includes optional `make check` / `ninja test` runs. Always run them for critical packages (`Glibc`, `GCC`, `Binutils`, `GMP`, `MPFR`, `MPC`) to verify correctness.
