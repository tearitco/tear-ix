# TEAR-IX RISC-V Port

## Current Status

| Component | Status | Notes |
|-----------|--------|-------|
| Kernel | 🔄 Stubs only | `riscv/stubs/` has rvemu integration |
| Rootfs | ❌ Not started | Needs debootstrap + qemu-user-static |
| Initramfs | ❌ Not started | Needs live-boot for riscv64 |
| GRUB EFI | ❌ Not started | `grub-efi-riscv64-bin` available |
| ISO Build | ❌ Not started | Multi-arch design documented |
| Testing | 🔄 rvemu only | `make riscv` runs rvemu stubs |

## Directory Structure

```
riscv/
├── stubs/                    # rvemu integration
│   ├── rvemu.c              # Main emulator
│   ├── memory.c             # Memory management
│   ├── cpu.c                # CPU emulation
│   └── Makefile
├── build/                    # Build artifacts (gitignored)
│   ├── kernel/              # RISC-V kernel build
│   ├── rootfs/              # RISC-V rootfs
│   └── iso/                 # RISC-V ISO output
├── scripts/
│   ├── build_kernel.sh      # Build RISC-V kernel
│   ├── build_rootfs.sh      # debootstrap riscv64
│   ├── build_initramfs.sh   # mkinitramfs for riscv64
│   └── build_iso.sh         # RISC-V ISO builder
└── configs/
    ├── kernel.config        # Kernel config for live-boot
    └── buildroot.config     # Buildroot config
```

## RISC-V Build Plan

### Phase 1: Kernel (Week 1)

#### Option A: Buildroot (Recommended)

```bash
# In riscv/scripts/build_kernel.sh
cd riscv/build
git clone https://github.com/buildroot/buildroot.git
cd buildroot
make qemu_riscv64_virt_defconfig
make menuconfig
# Enable: squashfs, overlayfs, loop, virtio, ext4, etc.
make linux-reconfigure
make linux
# Output: output/images/Image (kernel)
```

#### Option B: rvemu Kernel

```bash
# Use existing stubs
cd riscv/stubs
make
# Produces kernel binary compatible with rvemu
```

#### Option C: Ubuntu Kernel Package

```bash
# If linux-image-riscv64 exists for Jammy
# debootstrap will pull it during rootfs build
```

### Phase 2: Rootfs (Week 2)

```bash
# riscv/scripts/build_rootfs.sh
CHROOT_RISCV="riscv/build/rootfs"

# 1. Bootstrap (foreign stage)
sudo debootstrap --arch=riscv64 --variant=minbase --foreign jammy "$CHROOT_RISCV" http://ports.ubuntu.com/ubuntu-ports/

# 2. Copy qemu-user-static for second stage
sudo cp /usr/bin/qemu-riscv64-static "$CHROOT_RISCV/usr/bin/"

# 3. Second stage
sudo chroot "$CHROOT_RISCV" /debootstrap/debootstrap --second-stage

# 4. Configure apt
sudo tee "$CHROOT_RISCV/etc/apt/sources.list" > /dev/null <<'EOF'
deb http://ports.ubuntu.com/ubuntu-ports jammy main restricted universe multiverse
deb http://ports.ubuntu.com/ubuntu-ports jammy-updates main restricted universe multiverse
deb http://ports.ubuntu.com/ubuntu-ports jammy-security main restricted universe multiverse
EOF

# 4. Install packages (same as x86_64)
sudo mount --bind /dev "$CHROOT_RISCV/dev"
sudo mount --bind /sys "$CHROOT_RISCV/sys"
sudo mount --bind /proc "$CHROOT_RISCV/proc"

sudo chroot "$CHROOT_RISCV" bash -c "
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    linux-image-riscv64 \
    live-boot \
    live-config \
    systemd-sysv \
    xfce4 \
    xfce4-goodies \
    lightdm \
    lightdm-gtk-greeter \
    xorg \
    xserver-xorg-video-all \
    mesa-utils \
    pulseaudio \
    pulseaudio-utils \
    network-manager \
    network-manager-gnome \
    firefox \
    thunar \
    xfce4-terminal \
    sudo \
    fonts-dejavu-core \
    fonts-liberation2 \
    adwaita-icon-theme \
    gtk2-engines-murrine \
    gtk2-engines-pixbuf \
    librsvg2-bin
apt-get clean
rm -rf /var/lib/apt/lists/*
"

# 5. Configure live user, LightDM, theme (same as x86_64)
# ... copy theme files from branding/

# 6. Patch live-boot (same patch as x86_64)
sudo python3 ../iso/scripts/patch_liveboot.py --chroot "$CHROOT_RISCV"
```

### Phase 3: Initramfs (Week 2-3)

```bash
# riscv/scripts/build_initramfs.sh
CHROOT_RISCV="riscv/build/rootfs"

# Generate initramfs with live-boot hooks
sudo chroot "$CHROOT_RISCV" mkinitramfs -o /boot/initrd.img-$(ls /boot/vmlinuz-* | head -1 | sed 's/.*vmlinuz-//') $(ls /boot/vmlinuz-* | head -1 | sed 's/.*vmlinuz-//')

# Copy outputs
KERNEL_VER=$(ls "$CHROOT_RISCV/boot/vmlinuz-"* | head -1 | sed 's/.*vmlinuz-//')
sudo cp "$CHROOT_RISCV/boot/vmlinuz-$KERNEL_VER" ../iso/build/iso-root-riscv/live/vmlinuz-riscv64
sudo cp "$CHROOT_RISCV/boot/initrd.img-$KERNEL_VER" ../iso/build/iso-root-riscv/live/initrd-riscv64.img
```

### Phase 4: Squashfs (Week 3)

```bash
# Create required dirs (not mount points)
sudo mkdir -p "$CHROOT_RISCV/dev" "$CHROOT_RISCV/proc" "$CHROOT_RISCV/sys" "$CHROOT_RISCV/run"

# Build squashfs
sudo mksquashfs "$CHROOT_RISCV" ../iso/build/iso-root-riscv/live/filesystem-riscv64.squashfs \
    -comp xz -b 1M -noappend -e tmp var/tmp var/cache/apt
```

### Phase 5: GRUB EFI (Week 3)

```bash
# Build RISC-V GRUB EFI binary
sudo grub-mkimage -O riscv64-efi -o ../iso/build/iso-root-riscv/EFI/BOOT/BOOTRISCV64.EFI \
    -p "/boot/grub" part_msdos iso9660 search configfile linux linuxefi all_video png gfxterm

# Create ESP image (can share with x86_64)
# Or create separate: riscv_esp.img with BOOTRISCV64.EFI
```

### Phase 6: Multi-Arch ISO (Week 3-4)

```bash
# Combine in iso/build/iso-root-multiarch/
# Structure:
# live/
#   vmlinuz-x86_64
#   initrd-x86_64.img
#   filesystem-x86_64.squashfs
#   vmlinuz-riscv64
#   initrd-riscv64.img
#   filesystem-riscv64.squashfs
# EFI/BOOT/
#   BOOTX64.EFI
#   BOOTRISCV64.EFI
# boot/grub/grub.cfg (merged)

# Build with xorriso
sudo xorriso -as mkisofs -o tear-ix-multiarch.iso \
    -V "TEARIXJAMMY" \
    -eltorito-alt-boot \
    -e tear-ix_esp.img \
    -no-emul-boot \
    -iso-level 3 \
    -eltorito-platform efi \
    -boot-load-size 32768 \
    -isohybrid-gpt-basdat \
    iso-root-multiarch
```

## Testing RISC-V

### QEMU RISC-V64

```bash
# With UEFI firmware
qemu-system-riscv64 -machine virt -bios /usr/share/qemu-efi-riscv64/fw_dynamic.bin \
    -cdrom tear-ix-multiarch.iso -m 2G -nographic

# With graphical
qemu-system-riscv64 -machine virt -bios /usr/share/qemu-efi-riscv64/fw_dynamic.bin \
    -cdrom tear-ix-multiarch.iso -m 2G -vga std -display gtk
```

### rvemu (Project's Emulator)

```bash
# Build rvemu
cd riscv/stubs
make

# Run
./rvemu tear-ix-multiarch.iso
```

### Expected Boot Output (RISC-V)

```
UEFI Firmware → BOOTRISCV64.EFI → GRUB → Linux RISC-V kernel
→ initramfs → live-boot → squashfs → overlayfs → switch_root
→ systemd → graphical.target → XFCE + LightDM
```

## Known Challenges

### 1. Kernel Config
Must enable live-boot required modules:
```
CONFIG_SQUASHFS=y
CONFIG_OVERLAY_FS=y
CONFIG_BLK_DEV_LOOP=y
CONFIG_VIRTIO_BLK=y
CONFIG_VIRTIO_PCI=y
CONFIG_SCSI_MOD=y
CONFIG_SR_MOD=y
```

### 2. qemu-user-static Limitations
- Some packages may fail to install in chroot
- Workaround: Build rootfs natively on RISC-V hardware, or use buildroot

### 3. GRUB RISC-V
- `grub-efi-riscv64-bin` may not be in Jammy repos
- May need to build GRUB from source for RISC-V

### 4. Firmware
- QEMU: `/usr/share/qemu-efi-riscv64/fw_dynamic.bin`
- Real hardware: Needs U-Boot or EDK2 port

### 5. Graphics
- QEMU: `-vga std` works for basic display
- Real hardware: Needs RISC-V GPU drivers (rare)

## Resources

| Resource | URL |
|----------|-----|
| Ubuntu RISC-V Ports | http://ports.ubuntu.com/ubuntu-ports/ |
| QEMU RISC-V | https://www.qemu.org/docs/master/system/riscv.html |
| rvemu | https://github.com/rvemu/rvemu |
| GRUB RISC-V | https://git.savannah.gnu.org/cgit/grub.git |
| Buildroot | https://buildroot.org/ |
| EDK2 RISC-V | https://github.com/tianocore/edk2-platforms |

## Next Steps

1. **Immediate**: Build RISC-V kernel via buildroot
2. **Week 2**: debootstrap riscv64 rootfs with live-boot
3. **Week 3**: Generate initramfs, squashfs, GRUB EFI
4. **Week 4**: Build multi-arch ISO, test in QEMU
5. **Future**: Real hardware testing (StarFive VisionFive, SiFive HiFive, etc.)