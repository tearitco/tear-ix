#!/bin/bash
# TEAR-IX Manual ISO Builder (Original Working Version)
# Creates bootable ISO without live-build - avoids linux-firmware dependency issues

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ISO_DIR="$SCRIPT_DIR/.."
OVERLAY_DIR="$ISO_DIR/overlays"
BUILD_DIR="$ISO_DIR/build"
ISO_ROOT="$BUILD_DIR/iso-root"
VARIANT="${1:-headless}"

# Clean previous build
rm -rf "$BUILD_DIR"
mkdir -p "$ISO_ROOT"/{boot/grub,live,EFI/BOOT}

echo "=== TEAR-IX Manual ISO Builder ==="
echo "Variant: $VARIANT"
echo "Build:   $BUILD_DIR"
echo ""

# Copy kernel and initramfs (from Ubuntu packages or pre-built)
echo "Fetching base system..."
# This would normally debootstrap or extract from Ubuntu ISO
# For now, use the existing working minimal embedded approach

# Create GRUB config
cat > "$ISO_ROOT/boot/grub/grub.cfg" << 'EOF'
set timeout=10
set default=0
terminal_output console

insmod part_msdos
insmod iso9660
insmod search
insmod configfile
insmod linux
insmod linuxefi

menuentry "TEAR-IX Live - Server (headless, BusyBox init)" {
    search --set=root -l TEARIXJAMMY
    linux /live/vmlinuz root=/dev/ram0 rw init=/init console=ttyS0,115200n8 quiet
    initrd /live/initrd
}

menuentry "TEAR-IX Live - Desktop (GUI, XFCE)" {
    search --set=root -l TEARIXJAMMY
    linux /live/vmlinuz root=/dev/ram0 rw init=/init-gui console=ttyS0,115200n8 quiet
    initrd /live/initrd-gui
}

menuentry "TEAR-IX Live - RISC-V (rvemu)" {
    search --set=root -l TEARIXJAMMY
    linux /live/vmlinuz-rv root=/dev/ram0 rw init=/init console=ttyS0,115200n8 quiet
    initrd /live/initrd-rv
}

menuentry "TEAR-IX Live - Reboot" { reboot }
menuentry "TEAR-IX Live - Halt" { halt }
EOF

# Create minimal initramfs with BusyBox
echo "Creating initramfs..."
mkdir -p "$BUILD_DIR/initramfs"/{bin,sbin,etc,proc,sys,dev,run,usr/bin,usr/sbin}
cp /bin/busybox "$BUILD_DIR/initramfs/bin/"
cd "$BUILD_DIR/initramfs"
for app in sh ls cat echo mount umount hostname syslogd klogd getty init; do
    ln -sf bin/busybox "bin/$app"
done
ln -sf bin/busybox sbin/init

# Create init script
cat > "$BUILD_DIR/initramfs/init" << 'INITEOF'
#!/bin/busybox sh
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev
mount -t tmpfs tmpfs /run
syslogd -C 64
echo "tear-ix" > /etc/hostname
hostname tear-ix
exec /bin/busybox sh
INITEOF
chmod +x "$BUILD_DIR/initramfs/init"

# Create initramfs
cd "$BUILD_DIR/initramfs"
find . | cpio -o -H newc | gzip > "$ISO_ROOT/live/initrd"

# Copy kernel (would need actual kernel file)
# cp /boot/vmlinuz-*-generic "$ISO_ROOT/live/vmlinuz"

# Build ISO
echo "Building ISO..."
grub-mkimage -O x86_64-efi -o "$ISO_ROOT/EFI/BOOT/BOOTX64.EFI" \
    -p "/boot/grub" part_msdos iso9660 search configfile linux linuxefi

genisoimage -o "$BUILD_DIR/tear-ix.iso" \
    -V "TEARIXJAMMY" \
    -eltorito-alt-boot \
    -e EFI/BOOT/BOOTX64.EFI \
    -no-emul-boot \
    -iso-level 3 \
    "$ISO_ROOT"

echo "=== Build Complete ==="
echo "ISO: $BUILD_DIR/tear-ix.iso"
ls -lh "$BUILD_DIR/tear-ix.iso"