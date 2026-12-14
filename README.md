# TEAR-IX — Custom Ubuntu 22.04 Live ISO

**TEAR-IX** is a minimal Ubuntu 22.04 (Jammy Jelly) derivative with RPG fantasy theming, BusyBox init, UEFI x86_64 support, and a planned RISC-V port.

## Features

| Feature | x86_64 | RISC-V |
|---------|--------|--------|
| UEFI Boot | ✅ GRUB2 | 🔄 Planned (GRUB2/U-Boot) |
| Headless (BusyBox) | ✅ Working | 🔄 Stubs only |
| GUI (XFCE + LightDM) | ✅ Working | 🔄 Planned |
| Multi-arch ISO | 🔄 In Progress | 🔄 Planned |
| Fantasy Theme | Gold/Crimson/Tan/Purple | Same |

## Color Palette (Branding)

| Color | Hex | Usage |
|-------|-----|-------|
| Gold/Yellow | `#FFCC00` / `#FFD700` | Accents, highlights, text |
| Crimson Red | `#DC143C` | Borders, buttons, alerts |
| Tan/Brown | `#D2B48C` | Secondary text, backgrounds |
| Royal Purple | `#9370DB` | Headers, panel backgrounds |

## Quick Start

### Download / Build

```bash
# Clone
git clone https://github.com/TEARIT-HQ/TEAR-IX.git
cd TEAR-IX

# Build x86_64 GUI ISO (requires sudo)
make iso-gui

# Build x86_64 Headless ISO
make iso

# Build RISC-V (when ready)
make riscv

# Build multi-arch ISO (both x86_64 + RISC-V)
make multiarch
```

### Write to USB

```bash
# Identify USB device (BE CAREFUL!)
lsblk

# Write ISO (hybrid - works for both UEFI and BIOS)
sudo dd if=iso/build/tear-ix-gui.iso of=/dev/sdX bs=4M status=progress && sync
```

### Boot in QEMU (Testing)

```bash
# x86_64 UEFI
qemu-system-x86_64 -bios /usr/share/ovmf/OVMF.fd -cdrom iso/build/tear-ix-gui.iso -m 2G -vga std -display gtk

# RISC-V (when available)
make riscv  # builds and runs in rvemu
```

## ISO Variants

| ISO | Size | Use Case |
|-----|------|----------|
| `tear-ix-gui.iso` | ~1.1GB | Full XFCE desktop, LightDM autologin |
| `tear-ix.iso` | ~33MB | Headless BusyBox shell only |
| `tear-ix-multiarch.iso` | ~2.2GB | Both x86_64 + RISC-V on one USB |

## Directory Structure

```
TEAR-IX/
├── iso/
│   ├── config/           # live-build config (blocked by linux-firmware bug)
│   ├── hooks/            # live-build hooks
│   ├── overlays/         # Filesystem overlays
│   ├── scripts/          # Build scripts
│   │   ├── build_iso.sh      # Headless ISO builder (working)
│   │   ├── build_gui_v2.sh   # GUI ISO builder (working)
│   │   └── patch_liveboot.py # live-boot patches
│   └── build/            # Build artifacts (gitignored)
│       ├── tear-ix.iso           # Headless ISO
│       ├── tear-ix-gui.iso       # GUI ISO
│       ├── iso-root/             # Headless ISO root
│       └── iso-root-gui/         # GUI ISO root
├── riscv/
│   ├── stubs/            # rvemu integration stubs
│   ├── build/            # Build artifacts (gitignored)
│   └── scripts/          # RISC-V build scripts
├── branding/
│   ├── wallpaper.svg     # TEAR-IX gradient wallpaper
│   ├── theme-gtk3.css    # GTK3 theme
│   ├── theme-gtk2.rc     # GTK2 theme
│   └── xfwm4/            # XFWM4 window manager theme
├── docs/
│   ├── BUILD.md          # Detailed build instructions
│   ├── ARCHITECTURE.md   # Multi-arch design
│   ├── live-build-status.md  # live-build blocker docs
│   └── roadmap.md        # Project roadmap
├── ship/                 # Reference shipped ISOs
├── Makefile              # Build commands
└── AGENTS.md             # Agent workflow & constraints
```

## Build Process Overview

### x86_64 GUI ISO (Working)

```
1. debootstrap --variant=minbase jammy chroot-gui
2. Install: linux-image-generic, live-boot, live-config, xfce4, lightdm, xorg, mesa, pulseaudio, network-manager, firefox, themes
3. Configure: live user (autologin), LightDM, NetworkManager, XFCE panel, GTK/XFWM4 themes
4. Create squashfs: mksquashfs chroot-gui filesystem.squashfs -comp xz
5. Generate initramfs: mkinitramfs with live-boot hooks
6. Build ISO: xorriso with GRUB EFI + ESP image
7. Test: QEMU UEFI boot
```

### Key Scripts

| Script | Purpose |
|--------|---------|
| `iso/scripts/build_iso.sh` | Headless ISO (BusyBox init, 33MB) |
| `iso/scripts/build_gui_v2.sh` | GUI ISO (XFCE, 1.1GB) |
| `iso/scripts/patch_liveboot.py` | Fixes live-boot switch_root issue |

## Multi-Architecture ISO Design

Single ISO with both x86_64 and RISC-V:

```
ESP (FAT32)
├── EFI/BOOT/
│   ├── BOOTX64.EFI       # x86_64 GRUB
│   └── BOOTRISCV64.EFI   # RISC-V GRUB
├── grub/grub.cfg         # Menu entries for both arches
├── live/
│   ├── vmlinuz-x86_64
│   ├── initrd-x86_64.img
│   ├── filesystem-x86_64.squashfs
│   ├── vmlinuz-riscv64
│   ├── initrd-riscv64.img
│   └── filesystem-riscv64.squashfs
```

Each firmware loads its own EFI binary → GRUB → kernel/initrd/squashfs.

## RISC-V Port

**Status**: Scaffolding exists in `riscv/`, needs:
- RISC-V kernel (buildroot or rvemu)
- debootstrap with qemu-user-static for riscv64
- RISC-V GRUB EFI or U-Boot
- Test in rvemu / QEMU RISC-V

**Build command** (when ready):
```bash
make riscv
```

## Known Issues

| Issue | Status | Workaround |
|-------|--------|------------|
| live-build blocked by `linux-firmware` broken deps | 🔴 Blocked | Manual build scripts (`build_iso.sh`, `build_gui_v2.sh`) |
| live-boot `switch_root` kernel panic | ✅ Fixed | Patched `9990-main.sh` to call `exec switch_root` |
| live-config slow in QEMU | ⚠️ Known | Normal - faster on real hardware |
| RISC-V not yet bootable | 🔄 In Progress | Stubs only |

## Testing Checklist

- [ ] UEFI boot in QEMU (x86_64)
- [ ] GRUB menu appears with TEAR-IX colors
- [ ] Headless variant → BusyBox shell
- [ ] GUI variant → XFCE desktop, LightDM autologin
- [ ] Network (NetworkManager)
- [ ] Audio (PulseAudio)
- [ ] Theme colors correct (Gold/Crimson/Tan/Purple)
- [ ] USB write + boot on real hardware

## License

MIT — See LICENSE file.

## Links

- Upstream: Ubuntu 22.04 (Jammy)
- Base: debootstrap + live-boot + live-config
- Desktop: XFCE 4.16 + LightDM
- Emulation: QEMU + OVMF (x86_64), rvemu (RISC-V)