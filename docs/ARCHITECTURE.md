# TEAR-IX Architecture & Multi-Architecture Design

## System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                      TEAR-IX Live ISO                           │
├─────────────────────────────────────────────────────────────────┤
│  UEFI Firmware                                                  │
│    ├── x86_64 → loads EFI/BOOT/BOOTX64.EFI (GRUB x86_64)       │
│    └── RISC-V → loads EFI/BOOT/BOOTRISCV64.EFI (GRUB RISC-V)   │
├─────────────────────────────────────────────────────────────────┤
│  GRUB Bootloader (per-arch)                                     │
│    ├── Reads grub/grub.cfg (shared)                             │
│    ├── Loads kernel: live/vmlinuz-<arch>                        │
│    ├── Loads initramfs: live/initrd-<arch>.img                  │
│    └── Kernel params: boot=live root=/dev/ram0 rw init=/init   │
├─────────────────────────────────────────────────────────────────┤
│  Initramfs (per-arch)                                           │
│    ├── live-boot: finds squashfs on CD/USB                      │
│    ├── live-config: configures live user, hostname, etc.        │
│    ├── Mounts squashfs → /run/live/rootfs/filesystem.squashfs  │
│    ├── OverlayFS: lower=squashfs, upper=tmpfs, work=tmpfs      │
│    └── switch_root → /sbin/init (systemd)                       │
├─────────────────────────────────────────────────────────────────┤
│  Root Filesystem (per-arch squashfs)                            │
│    ├── /sbin/init → /lib/systemd/systemd                        │
│    ├── systemd: graphical.target (GUI) or multi-user.target    │
│    ├── XFCE + LightDM (GUI) or BusyBox (headless)              │
│    └── Persistent overlay for /home, /etc, /var                │
└─────────────────────────────────────────────────────────────────┘
```

## Multi-Architecture ISO Layout

### On-Disk Structure (ISO 9660 + ESP)

```
TEAR-IX-multiarch.iso
├── [BOOT]                    # El Torito boot catalog (BIOS fallback)
├── [ESP]                     # EFI System Partition (FAT16, 16MB)
│   └── EFI/BOOT/
│       ├── BOOTX64.EFI       # GRUB for x86_64 UEFI
│       └── BOOTRISCV64.EFI   # GRUB for RISC-V UEFI
├── boot/
│   └── grub/
│       ├── grub.cfg          # Unified menu (both arches)
│       ├── fonts/unicode.pf2 # GRUB font
│       └── tear-ix-background.png
├── live/
│   ├── vmlinuz-x86_64        # x86_64 kernel
│   ├── initrd-x86_64.img     # x86_64 initramfs (zstd)
│   ├── filesystem-x86_64.squashfs  # x86_64 rootfs (xz)
│   ├── vmlinuz-riscv64       # RISC-V kernel
│   ├── initrd-riscv64.img    # RISC-V initramfs (zstd)
│   └── filesystem-riscv64.squashfs # RISC-V rootfs (xz)
└── EFI/                      # Duplicate for some firmwares
    └── BOOT/
        ├── BOOTX64.EFI
        └── BOOTRISCV64.EFI
```

### GRUB Configuration (Shared)

```grub
# grub/grub.cfg - Single config for both architectures

set default=0
set timeout=10
insmod all_video
insmod png
insmod gfxterm

# TEAR-IX Theme
set color_normal=yellow/black
set color_highlight=red/yellow

# ┌─────────────────────────────────────────────────────────────┐
# │ x86_64 ENTRIES                                              │
# └─────────────────────────────────────────────────────────────┘
menuentry "TEAR-IX x86_64 GUI (XFCE)" --id=gui-x86 {
    echo "Loading x86_64 GUI..."
    linux /live/vmlinuz-x86_64 root=/dev/ram0 rw init=/init console=ttyS0,115200n8 boot=live components username=live hostname=tear-ix
    initrd /live/initrd-x86_64.img
}

menuentry "TEAR-IX x86_64 Headless" --id=headless-x86 {
    linux /live/vmlinuz-x86_64 root=/dev/ram0 rw init=/init console=ttyS0,115200n8 boot=live components quiet
    initrd /live/initrd-x86_64.img
}

# ┌─────────────────────────────────────────────────────────────┐
# │ RISC-V ENTRIES                                              │
# └─────────────────────────────────────────────────────────────┘
menuentry "TEAR-IX RISC-V GUI (XFCE)" --id=gui-riscv {
    echo "Loading RISC-V GUI..."
    linux /live/vmlinuz-riscv64 root=/dev/ram0 rw init=/init console=ttyS0,115200n8 boot=live components username=live hostname=tear-ix
    initrd /live/initrd-riscv64.img
}

menuentry "TEAR-IX RISC-V Headless" --id=headless-riscv {
    linux /live/vmlinuz-riscv64 root=/dev/ram0 rw init=/init console=ttyS0,115200n8 boot=live components quiet
    initrd /live/initrd-riscv64.img
}

submenu "Advanced Options" {
    # Debug entries for both arches...
}
```

## Per-Architecture Components

### x86_64 (Working)

| Component | Source | Build Method |
|-----------|--------|--------------|
| Kernel | Ubuntu `linux-image-generic` | `apt install` in chroot |
| Initramfs | `live-boot` + `live-config` | `mkinitramfs` in chroot |
| Rootfs | debootstrap + packages | `mksquashfs` |
| GRUB EFI | `grub-efi-amd64-bin` | `grub-mkimage -O x86_64-efi` |
| ESP Image | FAT16 + GRUB | `mkfs.fat` + copy |

### RISC-V (Planned)

| Component | Source | Build Method |
|-----------|--------|--------------|
| Kernel | buildroot / rvemu | Cross-compile or buildroot |
| Initramfs | `live-boot` + `live-config` (riscv64) | `mkinitramfs` in riscv64 chroot |
| Rootfs | debootstrap --arch=riscv64 | `mksquashfs` (qemu-user-static) |
| GRUB EFI | `grub-efi-riscv64-bin` | `grub-mkimage -O riscv64-efi` |
| ESP Image | Same FAT16 | Same process |

## Build Pipeline

```
┌────────────────────────────────────────────────────────────────────┐
│                         make multiarch                              │
├────────────────────────────────────────────────────────────────────┤
│                                                                    │
│  ┌──────────────────────┐    ┌──────────────────────┐            │
│  │   BUILD x86_64       │    │   BUILD RISC-V       │            │
│  │   ─────────────      │    │   ─────────────      │            │
│  │ 1. debootstrap amd64 │    │ 1. debootstrap riscv64│            │
│  │    (native)          │    │    (qemu-user-static) │            │
│  │ 2. Install packages  │    │ 2. Install packages  │            │
│  │ 3. Configure theme   │    │ 3. Configure theme   │            │
│  │ 4. Patch live-boot   │    │ 4. Patch live-boot   │            │
│  │ 5. mkinitramfs       │    │ 5. mkinitramfs       │            │
│  │ 6. mksquashfs        │    │ 6. mksquashfs        │            │
│  │ 7. grub-mkimage      │    │ 7. grub-mkimage      │            │
│  │    (x86_64-efi)      │    │    (riscv64-efi)     │            │
│  └──────────┬───────────┘    └──────────┬───────────┘            │
│             │                           │                        │
│             └───────────────┬───────────┘                        │
│                             ▼                                    │
│              ┌──────────────────────────────┐                    │
│              │   COMBINE INTO ISO ROOT      │                    │
│              │   ──────────────────────     │                    │
│              │ live/                        │                    │
│              │   vmlinuz-x86_64             │                    │
│              │   initrd-x86_64.img          │                    │
│              │   filesystem-x86_64.squashfs │                    │
│              │   vmlinuz-riscv64            │                    │
│              │   initrd-riscv64.img         │                    │
│              │   filesystem-riscv64.squashfs│                    │
│              │                              │                    │
│              │ boot/grub/grub.cfg (merged)  │                    │
│              │ EFI/BOOT/                    │                    │
│              │   BOOTX64.EFI                │                    │
│              │   BOOTRISCV64.EFI            │                    │
│              └──────────────┬───────────────┘                    │
│                             ▼                                    │
│              ┌──────────────────────────────┐                    │
│              │   xorriso → multiarch.iso    │                    │
│              │   -eltorito-alt-boot         │                    │
│              │   -e ESP.img                 │                    │
│              │   -isohybrid-gpt-basdat      │                    │
│              └──────────────────────────────┘                    │
│                                                                    │
└────────────────────────────────────────────────────────────────────┘
```

## Size Estimates

| Component | x86_64 | RISC-V | Combined |
|-----------|--------|--------|----------|
| Kernel | ~12 MB | ~12 MB | ~24 MB |
| Initramfs | ~82 MB | ~82 MB | ~164 MB |
| Squashfs | ~915 MB | ~915 MB | ~1.83 GB |
| GRUB EFI | ~1 MB | ~1 MB | ~2 MB |
| ESP Image | 16 MB | (shared) | 16 MB |
| **Total** | **~1.03 GB** | **~1.01 GB** | **~2.04 GB** |

## Boot Flow Details

### x86_64 UEFI Boot

1. Firmware reads ESP → `EFI/BOOT/BOOTX64.EFI`
2. GRUB x86_64 loads → parses `grub.cfg`
3. User selects entry → GRUB loads `vmlinuz-x86_64` + `initrd-x86_64.img`
4. Kernel boots → initramfs runs → live-boot finds squashfs
5. OverlayFS mounted → `switch_root` → systemd → graphical.target

### RISC-V UEFI Boot

1. Firmware reads ESP → `EFI/BOOT/BOOTRISCV64.EFI`
2. GRUB RISC-V loads → parses same `grub.cfg`
3. User selects RISC-V entry → GRUB loads `vmlinuz-riscv64` + `initrd-riscv64.img`
4. Same flow as x86_64 but with RISC-V binaries

## Key Design Decisions

### 1. Shared GRUB Config
Single `grub.cfg` with architecture-specific menu entries. GRUB ignores entries for wrong architecture (wrong binary format).

### 2. Separate Live Directories
Each architecture has its own `vmlinuz-<arch>`, `initrd-<arch>.img`, `filesystem-<arch>.squashfs`. No conflicts.

### 3. Dual EFI Binaries on Single ESP
UEFI spec allows multiple `BOOT<ARCH>.EFI` files. Firmware selects based on architecture.

### 4. Hybrid ISO (BIOS + UEFI)
`-isohybrid-gpt-basdat` creates ISO bootable on both BIOS (El Torito) and UEFI.

## RISC-V Specific Challenges

### Kernel
- Need RISC-V kernel with same config as x86_64 (live-boot modules: squashfs, overlay, loop, virtio)
- Options: buildroot, rvemu kernel, or Ubuntu's `linux-image-riscv64` (if available for Jammy)

### Userspace
- `debootstrap --arch=riscv64 --foreign` + `qemu-riscv64-static` for second stage
- All packages available in Ubuntu ports: `http://ports.ubuntu.com/ubuntu-ports/`

### GRUB
- `grub-efi-riscv64-bin` package provides `grub-mkimage -O riscv64-efi`
- Tested in QEMU RISC-V with `-bios /usr/share/qemu-efi-riscv64/fw_dynamic.bin`

### Testing
```bash
# QEMU RISC-V
qemu-system-riscv64 -machine virt -bios /usr/share/qemu-efi-riscv64/fw_dynamic.bin \
    -cdrom tear-ix-multiarch.iso -m 2G -nographic

# rvemu (project's stub)
make riscv  # uses rvemu from riscv/stubs/
```

## Future: Adding ARM64

Same pattern - add:
- `BOOTAA64.EFI` 
- `vmlinuz-aarch64`, `initrd-aarch64.img`, `filesystem-aarch64.squashfs`
- GRUB menu entries for ARM64
- debootstrap with `--arch=arm64`

## Testing Matrix

| Platform | x86_64 GUI | x86_64 Headless | RISC-V GUI | RISC-V Headless |
|----------|------------|-----------------|------------|-----------------|
| QEMU UEFI | ✅ | ✅ | 🔄 | 🔄 |
| Real HW UEFI | ✅ | ✅ | ❓ | ❓ |
| rvemu | N/A | N/A | 🔄 | 🔄 |
| Ventoy USB | ✅ | ✅ | 🔄 | 🔄 |

## Implementation Checklist

### Phase 1: RISC-V Kernel & Rootfs
- [ ] Build RISC-V kernel (buildroot or rvemu)
- [ ] debootstrap riscv64 with qemu-user-static
- [ ] Install live-boot, live-config, xfce4, lightdm
- [ ] Apply same theme patches

### Phase 2: RISC-V Initramfs & GRUB
- [ ] mkinitramfs in RISC-V chroot
- [ ] grub-mkimage -O riscv64-efi
- [ ] Create RISC-V ESP image

### Phase 3: Multi-Arch ISO
- [ ] Combine both arches in iso-root-multiarch/
- [ ] Merge GRUB configs
- [ ] xorriso with both EFI binaries
- [ ] Test in QEMU (both arches)

### Phase 4: Validation
- [ ] USB write + boot x86_64 hardware
- [ ] USB write + boot RISC-V hardware (if available)
- [ ] Ventoy compatibility