# TEAR-IX Build Guide

Detailed build instructions for x86_64 and RISC-V variants.

## Prerequisites

### Host System (Ubuntu 22.04+ recommended)

```bash
sudo apt update
sudo apt install -y \
    debootstrap \
    squashfs-tools \
    xorriso \
    grub-efi-amd64-bin \
    grub-efi-riscv64-bin \
    qemu-system-x86 \
    qemu-system-riscv64 \
    qemu-efi-riscv64 \
    ovmf \
    python3 \
    dosfstools \
    cpio \
    zstd \
    wget \
    curl
```

### For RISC-V (additional)

```bash
sudo apt install -y \
    qemu-user-static \
    binfmt-support \
    buildroot \
    linux-source  # for kernel config reference
```

## Build Commands

### Quick Reference

```bash
# From TEAR-IX root directory

make iso          # Build x86_64 headless ISO (~33MB)
make iso-gui      # Build x86_64 GUI ISO (~1.1GB) 
make riscv        # Build RISC-V ISO (stubs only currently)
make multiarch    # Build combined x86_64 + RISC-V ISO
make test         # Run validation checks
make clean        # Remove build artifacts
make all          # Build all variants
```

## Detailed: x86_64 GUI ISO Build

### Step 1: Bootstrap Base System

```bash
WORKDIR="iso/build"
CHROOT_DIR="$WORKDIR/chroot-gui"

sudo debootstrap --arch=amd64 --variant=minbase jammy "$CHROOT_DIR" http://archive.ubuntu.com/ubuntu/
```

### Step 2: Configure APT Sources

```bash
sudo tee "$CHROOT_DIR/etc/apt/sources.list" > /dev/null <<'EOF'
deb http://archive.ubuntu.com/ubuntu jammy main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu jammy-security main restricted universe multiverse
EOF
```

### Step 3: Install Packages in Chroot

```bash
sudo mount --bind /dev "$CHROOT_DIR/dev"
sudo mount --bind /sys "$CHROOT_DIR/sys"
sudo mount --bind /proc "$CHROOT_DIR/proc"
sudo cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"

sudo chroot "$CHROOT_DIR" bash -c "
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    linux-image-generic \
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
    thunar-archive-plugin \
    gvfs \
    gvfs-backends \
    file-roller \
    mousepad \
    ristretto \
    xfce4-terminal \
    sudo \
    curl \
    wget \
    vim \
    htop \
    neofetch \
    ca-certificates \
    fonts-dejavu-core \
    fonts-liberation2 \
    adwaita-icon-theme \
    gtk2-engines-murrine \
    gtk2-engines-pixbuf \
    librsvg2-bin
apt-get clean
rm -rf /var/lib/apt/lists/*
"
```

### Step 4: Configure Live User & Autologin

```bash
sudo chroot "$CHROOT_DIR" bash -c "
useradd -m -s /bin/bash -G sudo,video,audio,plugdev,netdev live
echo 'live:live' | chpasswd
echo 'live ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/live

# LightDM autologin
mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm.conf.d/50-autologin.conf <<'LIGHTDM_EOF'
[Seat:*]
autologin-user=live
autologin-user-timeout=0
user-session=xfce
greeter-session=lightdm-gtk-greeter
LIGHTDM_EOF

# LightDM GTK greeter
cat > /etc/lightdm/lightdm-gtk-greeter.conf <<'GREETER_EOF'
[greeter]
background=/usr/share/backgrounds/tear-ix-wallpaper.png
theme-name=TEAR-IX
icon-theme-name=Adwaita
font-name=DejaVu Sans 10
show-indicators=~host;~spacer;~clock;~spacer;~layout;~session;~a11y;~power
clock-format=%H:%M
panel-position=bottom
GREETER_EOF

systemctl set-default graphical.target
systemctl enable lightdm
systemctl enable NetworkManager
"
```

### Step 5: Apply TEAR-IX Theme

```bash
# Create theme directories
sudo mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-3.0"
sudo mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-2.0"
sudo mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-4.0"
sudo mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/xfwm4"
sudo mkdir -p "$CHROOT_DIR/usr/share/backgrounds"

# Copy theme files from branding/ directory
sudo cp branding/wallpaper.svg "$CHROOT_DIR/usr/share/backgrounds/tear-ix-wallpaper.svg"
sudo chroot "$CHROOT_DIR" rsvg-convert -w 1920 -h 1080 /usr/share/backgrounds/tear-ix-wallpaper.svg -o /usr/share/backgrounds/tear-ix-wallpaper.png

# GTK3 theme
sudo cp branding/theme-gtk3.css "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-3.0/gtk.css"
sudo cp branding/theme-gtk3.css "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-4.0/gtk.css"

# GTK2 theme
sudo cp branding/theme-gtk2.rc "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-2.0/gtkrc"

# XFWM4 theme
sudo cp branding/xfwm4/themerc "$CHROOT_DIR/usr/share/themes/TEAR-IX/xfwm4/themerc"

# XFCE config for live user
sudo mkdir -p "$CHROOT_DIR/home/live/.config/xfce4/xfconf/xfce-perchannel-xml"
sudo cp branding/xsettings.xml "$CHROOT_DIR/home/live/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
sudo cp branding/panel.xml "$CHROOT_DIR/home/live/.config/xfce4/panel/default.xml"
sudo chroot "$CHROOT_DIR" chown -R live:live /home/live/.config
```

### Step 6: Patch live-boot (Critical Fix)

The live-boot `9990-main.sh` must call `exec switch_root` instead of returning to initramfs init.

```bash
# Apply patch
sudo python3 iso/scripts/patch_liveboot.py
```

This modifies `chroot-gui/lib/live/boot/9990-main.sh` to add at end of `Live()` function:
```bash
# Move virtual filesystems
mount -n -o move /dev ${rootmnt}/dev 2>/dev/null || mount --bind /dev ${rootmnt}/dev
mount -n -o move /proc ${rootmnt}/proc 2>/dev/null || mount --bind /proc ${rootmnt}/proc
mount -n -o move /sys ${rootmnt}/sys 2>/dev/null || mount --bind /sys ${rootmnt}/sys
mount -n -o move /run ${rootmnt}/run 2>/dev/null || mount --bind /run ${rootmnt}/run

# Switch root and exec systemd
exec switch_root ${rootmnt} /sbin/init
```

### Step 7: Generate Initramfs

```bash
sudo chroot "$CHROOT_DIR" mkinitramfs -o /boot/initrd.img-$(ls /boot/vmlinuz-* | head -1 | sed 's/.*vmlinuz-//') $(ls /boot/vmlinuz-* | head -1 | sed 's/.*vmlinuz-//')
```

Copy to ISO root:
```bash
KERNEL_VER=$(ls "$CHROOT_DIR/boot/vmlinuz-"* | head -1 | sed 's/.*vmlinuz-//')
sudo cp "$CHROOT_DIR/boot/vmlinuz-$KERNEL_VER" iso/build/iso-root-gui/live/vmlinuz
sudo cp "$CHROOT_DIR/boot/initrd.img-$KERNEL_VER" iso/build/iso-root-gui/live/initrd.img
```

### Step 8: Create Squashfs

```bash
# Create required directories (not mount points)
sudo mkdir -p "$CHROOT_DIR/dev" "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/run"

# Build squashfs (exclude temp/cache only)
sudo mksquashfs "$CHROOT_DIR" iso/build/iso-root-gui/live/filesystem.squashfs \
    -comp xz -b 1M -noappend \
    -e tmp var/tmp var/cache/apt
```

### Step 9: Create GRUB Config

```bash
sudo tee iso/build/iso-root-gui/boot/grub/grub.cfg > /dev/null <<'GRUB_EOF'
set default=0
set timeout=10
set gfxmode=1920x1080
set gfxpayload=keep
insmod all_video
insmod png
insmod gfxterm

# TEAR-IX colors
set color_normal=yellow/black
set color_highlight=red/yellow
set menu_color_normal=yellow/black
set menu_color_highlight=red/yellow

menuentry "TEAR-IX GUI (XFCE Desktop)" --id=gui {
    echo "Loading TEAR-IX GUI..."
    linux /live/vmlinuz root=/dev/ram0 rw init=/init console=ttyS0,115200n8 boot=live components username=live hostname=tear-ix
    initrd /live/initrd.img
}

menuentry "TEAR-IX Headless (BusyBox Shell)" --id=headless {
    echo "Loading TEAR-IX Headless..."
    linux /live/vmlinuz-headless root=/dev/ram0 rw init=/init console=ttyS0,115200n8 boot=live components quiet
    initrd /live/initrd-headless
}
GRUB_EOF
```

### Step 10: Build GRUB EFI + ESP Image

```bash
# Create GRUB EFI binary
sudo grub-mkimage -O x86_64-efi -o iso/build/iso-root-gui/EFI/BOOT/BOOTX64.EFI \
    -p "/boot/grub" part_msdos iso9660 search configfile linux linuxefi all_video png gfxterm

# Create ESP image (16MB FAT16)
sudo dd if=/dev/zero of=iso/build/tear-ix-gui_esp.img bs=1M count=16
sudo mkfs.fat -F16 -n "TEARIXESP" iso/build/tear-ix-gui_esp.img
mkdir -p esp-mnt
sudo mount -o loop iso/build/tear-ix-gui_esp.img esp-mnt
sudo mkdir -p esp-mnt/EFI/BOOT
sudo cp iso/build/iso-root-gui/EFI/BOOT/BOOTX64.EFI esp-mnt/EFI/BOOT/
sudo umount esp-mnt
rmdir esp-mnt

# Copy ESP to ISO root
sudo cp iso/build/tear-ix-gui_esp.img iso/build/iso-root-gui/tear-ix_esp.img
```

### Step 11: Build Final ISO

```bash
cd iso/build
sudo xorriso -as mkisofs -o tear-ix-gui.iso \
    -V "TEARIXJAMMY" \
    -eltorito-alt-boot \
    -e tear-ix_esp.img \
    -no-emul-boot \
    -iso-level 3 \
    -eltorito-platform efi \
    -boot-load-size 32768 \
    -isohybrid-gpt-basdat \
    iso-root-gui
```

### Step 12: Test

```bash
# UEFI boot test
qemu-system-x86_64 -bios /usr/share/ovmf/OVMF.fd -cdrom iso/build/tear-ix-gui.iso -m 2G -vga std -display gtk

# Or headless serial test
qemu-system-x86_64 -bios /usr/share/ovmf/OVMF.fd -cdrom iso/build/tear-ix-gui.iso -m 2G -vga std -nographic
```

## Detailed: RISC-V Build (Planned)

### Step 1: Build RISC-V Kernel (buildroot)

```bash
cd riscv
# Use buildroot to build Linux kernel for RISC-V
make -C buildroot linux-reconfigure
make -C buildroot linux
# Copy kernel: buildroot/output/images/Image -> iso/build/iso-root-riscv/live/vmlinuz
```

### Step 2: Bootstrap RISC-V Rootfs

```bash
CHROOT_RISCV="iso/build/chroot-riscv"

sudo debootstrap --arch=riscv64 --variant=minbase --foreign jammy "$CHROOT_RISCV" http://ports.ubuntu.com/ubuntu-ports/

# Second stage (needs qemu-user-static)
sudo cp /usr/bin/qemu-riscv64-static "$CHROOT_RISCV/usr/bin/"
sudo chroot "$CHROOT_RISCV" /debootstrap/debootstrap --second-stage
```

### Step 3: Install Packages (same as x86_64 but riscv64)

```bash
# Mount virtual filesystems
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
    xfce4 \
    lightdm \
    xorg \
    mesa-utils \
    pulseaudio \
    network-manager \
    firefox \
    thunar \
    xfce4-terminal \
    sudo \
    fonts-dejavu-core \
    adwaita-icon-theme \
    gtk2-engines-murrine \
    gtk2-engines-pixbuf
apt-get clean
"
```

### Step 4: Build RISC-V GRUB EFI

```bash
sudo grub-mkimage -O riscv64-efi -o iso/build/iso-root-riscv/EFI/BOOT/BOOTRISCV64.EFI \
    -p "/boot/grub" part_msdos iso9660 search configfile linux linuxefi
```

### Step 5: Build Multi-Arch ISO

Combine both architectures into single ISO with dual EFI binaries.

## Debugging

### Common Issues

| Problem | Solution |
|---------|----------|
| `mkinitramfs` fails | Ensure `/dev`, `/proc`, `/sys` mounted in chroot |
| `switch_root` kernel panic | Verify live-boot patch applied |
| Squashfs missing `/dev` | Create dirs before mksquashfs, don't exclude them |
| GRUB not booting | Check ESP image has correct EFI binary |
| QEMU no display | Use `-display gtk` or `-nographic` |

### Verbose Build

```bash
# Debug initramfs generation
sudo chroot "$CHROOT_DIR" mkinitramfs -v -o /boot/initrd.img-... ...

# Debug squashfs
sudo mksquashfs ... -info

# Debug GRUB
sudo grub-mkimage -v ...
```

## Cleanup

```bash
# Unmount chroot
for m in $(mount | grep chroot-gui | awk '{print $3}' | sort -r); do
    sudo umount -l "$m"
done

# Remove build artifacts
make clean
# or manually:
sudo rm -rf iso/build/chroot-gui iso/build/iso-root-gui iso/build/tear-ix-gui.iso
```

## Automation

The full automated build is in `iso/scripts/build_gui_v2.sh` - run with:

```bash
sudo bash iso/scripts/build_gui_v2.sh
```