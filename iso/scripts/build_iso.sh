#!/bin/bash
# TEAR-IX Manual ISO Builder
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

# Use shipped ISO's kernel/initrd for reliable boot (avoids linux-firmware bug)
SHIPPED_ISO="/home/jb/Desktop/ele-desk+cal/TEAR-IX/ship/tear-ix_uefi.iso"
if [ -f "$SHIPPED_ISO" ]; then
    echo "Using shipped ISO kernel and initrd..."
    mkdir -p /tmp/ship-mnt
    sudo mount -o loop "$SHIPPED_ISO" /tmp/ship-mnt
    sudo cp /tmp/ship-mnt/live/initrd "$ISO_ROOT/live/initrd"
    sudo cp /tmp/ship-mnt/live/vmlinuz "$ISO_ROOT/live/vmlinuz"
    sudo umount /tmp/ship-mnt
    rmdir /tmp/ship-mnt
    echo "  Using shipped kernel/initrd (verified working)"
else
    echo "WARNING: Shipped ISO not found at $SHIPPED_ISO"
    echo "Creating minimal initramfs..."
    mkdir -p "$BUILD_DIR/initramfs"/{bin,sbin,etc,proc,sys,dev,run,usr/bin,usr/sbin}
    cp /bin/busybox "$BUILD_DIR/initramfs/bin/"
    cd "$BUILD_DIR/initramfs"
    for app in sh ls cat echo mount umount hostname syslogd klogd getty init uname mknod date printenv env chmod rmdir ps df mkdir chown; do
        ln -sf bin/busybox "bin/$app"
    done
    ln -sf bin/busybox sbin/init

    cat > "$BUILD_DIR/initramfs/init" << 'INITEOF'
#!/bin/sh
PATH=/sbin:/bin:/usr/sbin:/usr/bin
mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sysfs /sys 2>/dev/null || true
[ -c /dev/console ] || mknod /dev/console c 5 1
[ -c /dev/null ] || mknod /dev/null c 1 3
[ -c /dev/tty0 ] || mknod /dev/tty0 c 4 0
[ -c /dev/ttyS0 ] || mknod /dev/ttyS0 c 4 64
exec /bin/busybox sh
INITEOF
    chmod +x "$BUILD_DIR/initramfs/init"

    cd "$BUILD_DIR/initramfs"
    find . | cpio -o -H newc > "$ISO_ROOT/live/initrd"

    KERNEL=$(ls -t /boot/vmlinuz-*-generic 2>/dev/null | head -1)
    if [ -n "$KERNEL" ]; then
        sudo cp "$KERNEL" "$ISO_ROOT/live/vmlinuz"
    else
        echo "WARNING: No kernel found in /boot/"
    fi
fi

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

# Build ISO
echo "Building ISO..."
grub-mkimage -O x86_64-efi -o "$ISO_ROOT/EFI/BOOT/BOOTX64.EFI" \
    -p "/boot/grub" part_msdos iso9660 search configfile linux linuxefi

# Create ESP image (16MB) for UEFI boot - matches shipped ISO structure
echo "Creating ESP image..."
dd if=/dev/zero of="$BUILD_DIR/tear-ix_esp.img" bs=1M count=16
mkfs.fat -F16 -n "TEARIXESP" "$BUILD_DIR/tear-ix_esp.img"
mkdir -p "$BUILD_DIR/esp-mnt"
mount -o loop "$BUILD_DIR/tear-ix_esp.img" "$BUILD_DIR/esp-mnt"
mkdir -p "$BUILD_DIR/esp-mnt/EFI/BOOT"
cp "$ISO_ROOT/EFI/BOOT/BOOTX64.EFI" "$BUILD_DIR/esp-mnt/EFI/BOOT/"
umount "$BUILD_DIR/esp-mnt"
rmdir "$BUILD_DIR/esp-mnt"

# Copy ESP image to ISO root for xorriso
cp "$BUILD_DIR/tear-ix_esp.img" "$ISO_ROOT/tear-ix_esp.img"

# Copy GRUB font
mkdir -p "$ISO_ROOT/boot/grub/fonts"
cp /usr/share/grub/unicode.pf2 "$ISO_ROOT/boot/grub/fonts/" 2>/dev/null || true

# Use xorriso for proper UEFI boot support (matching shipped ISO exactly)
xorriso -as mkisofs -o "$BUILD_DIR/tear-ix.iso" \
    -V "TEARIXJAMMY" \
    -eltorito-alt-boot \
    -e tear-ix_esp.img \
    -no-emul-boot \
    -iso-level 3 \
    -eltorito-platform efi \
    -boot-load-size 32768 \
    -isohybrid-gpt-basdat \
    "$ISO_ROOT"

echo "=== Build Complete ==="
echo "ISO: $BUILD_DIR/tear-ix.iso"
ls -lh "$BUILD_DIR/tear-ix.iso"