#!/bin/bash
# TEAR-IX GUI Variant Builder
# Creates initrd-gui with X11, LightDM, XFCE, fantasy theming

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ISO_DIR="$SCRIPT_DIR/.."
BUILD_DIR="$ISO_DIR/build"
ISO_ROOT="$BUILD_DIR/iso-root"
GUI_INITRAMFS_DIR="$BUILD_DIR/initramfs-gui"

echo "=== TEAR-IX GUI Variant Builder ==="
echo "Building initrd-gui with XFCE desktop..."
echo ""

# Clean and create GUI initramfs directory
rm -rf "$GUI_INITRAMFS_DIR"
mkdir -p "$GUI_INITRAMFS_DIR"/{bin,sbin,etc,proc,sys,dev,run,tmp,var,lib,lib64,usr,root,home,opt,srv,media,mnt}

# Use shipped ISO's kernel
SHIPPED_ISO="/home/jb/Desktop/ele-desk+cal/TEAR-IX/ship/tear-ix_uefi.iso"
if [ -f "$SHIPPED_ISO" ]; then
    echo "Extracting shipped kernel..."
    mkdir -p /tmp/ship-mnt
    sudo mount -o loop "$SHIPPED_ISO" /tmp/ship-mnt
    sudo cp /tmp/ship-mnt/live/vmlinuz "$ISO_ROOT/live/vmlinuz"
    sudo umount /tmp/ship-mnt
    rmdir /tmp/ship-mnt
fi

# Create GUI initramfs using a minimal chroot approach
echo "Setting up GUI chroot..."
CHROOT_DIR="$BUILD_DIR/chroot-gui"
rm -rf "$CHROOT_DIR"
mkdir -p "$CHROOT_DIR"

# Bootstrap minimal Ubuntu
debootstrap --variant=minbase --include=busybox-static,ca-certificates jammy "$CHROOT_DIR" http://archive.ubuntu.com/ubuntu

# Configure chroot
cat > "$CHROOT_DIR/etc/apt/sources.list" << 'EOF'
deb http://archive.ubuntu.com/ubuntu jammy main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu jammy-security main restricted universe multiverse
EOF

# Mount necessary filesystems
mount -t proc proc "$CHROOT_DIR/proc"
mount -t sysfs sysfs "$CHROOT_DIR/sys"
mount -o bind /dev "$CHROOT_DIR/dev"

# Install GUI packages in chroot
cat > "$CHROOT_DIR/install-gui.sh" << 'INSTALLGUI'
#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
    linux-image-generic \
    grub-efi-amd64 \
    grub-efi-amd64-bin \
    live-boot \
    live-config \
    busybox-static \
    xserver-xorg \
    xserver-xorg-video-all \
    xserver-xorg-input-all \
    xinit \
    lightdm \
    lightdm-gtk-greeter \
    xfce4 \
    xfce4-goodies \
    xfce4-terminal \
    thunar \
    mesa-utils \
    fonts-dejavu \
    fonts-liberation \
    adwaita-icon-theme \
    gnome-themes-extra \
    gtk2-engines-murrine \
    gtk2-engines-pixbuf \
    policykit-1 \
    pulseaudio \
    alsa-utils \
    network-manager \
    wireless-tools \
    wpasupplicant \
    vim-tiny \
    less \
    curl \
    ca-certificates

# Hold linux-firmware to avoid broken deps
apt-mark hold linux-firmware 2>/dev/null || true

# Configure LightDM autologin
mkdir -p /etc/lightdm
cat > /etc/lightdm/lightdm.conf << 'LIGHTDM'
[Seat:*]
greeter-session=lightdm-gtk-greeter
user-session=xfce
autologin-user=live
autologin-user-timeout=0
LIGHTDM

# Create live user
useradd -m -s /bin/bash -G sudo,video,audio live
echo "live:live" | chpasswd
echo "live ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/live
chmod 440 /etc/sudoers.d/live

# Configure hostname
echo "tear-ix" > /etc/hostname

# Clean up
apt-get clean
rm -rf /var/lib/apt/lists/*
INSTALLGUI

chmod +x "$CHROOT_DIR/install-gui.sh"
chroot "$CHROOT_DIR" /install-gui.sh

# Unmount chroot
umount "$CHROOT_DIR/dev"
umount "$CHROOT_DIR/sys"
umount "$CHROOT_DIR/proc"

# Create initramfs from chroot
echo "Creating initrd-gui from chroot..."
cd "$CHROOT_DIR"
find . | cpio -o -H newc | gzip > "$ISO_ROOT/live/initrd-gui"
echo "initrd-gui size: $(du -h "$ISO_ROOT/live/initrd-gui" | cut -f1)"

# Cleanup
rm -rf "$CHROOT_DIR"

echo "=== GUI Variant Build Complete ==="
echo "initrd-gui: $ISO_ROOT/live/initrd-gui"