#!/usr/bin/env bash
# TEAR-IX Dependency Installer
# Installs live-build and all required build dependencies

set -euo pipefail

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  🛡️  TEAR-IX Dependency Installer  tear-ix ; by tear-it co  ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Check if running as root or with sudo
if [ "$EUID" -ne 0 ]; then
    echo "This script needs sudo privileges to install packages."
    echo "Run with: sudo ./install_deps.sh"
    exit 1
fi

echo "📦 Updating package list..."
apt-get update

echo ""
echo "🔧 Installing core build tools..."
apt-get install -y \
    live-build \
    live-boot \
    live-config \
    grub-efi-amd64 \
    grub-efi-amd64-bin \
    linux-image-generic \
    busybox \
    syslinux \
    genisoimage \
    qemu-system-x86_64 \
    ovmf \
    python3 \
    cpio \
    squashfs-tools \
    dosfstools \
    mtools

echo ""
echo "🖥️ Installing GUI variant dependencies (optional)..."
read -p "Install XFCE/Calamares for GUI variant? [y/N] " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    apt-get install -y \
        xfce4 \
        xfce4-goodies \
        lightdm \
        calamares \
        calamares-settings-ubuntu \
        plymouth \
        plymouth-theme-ubuntu-logo
fi

echo ""
echo "🔮 Installing RISC-V cross-compile tools (optional)..."
read -p "Install RISC-V cross-compiler? [y/N] " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    apt-get install -y \
        gcc-riscv64-linux-gnu \
        g++-riscv64-linux-gnu \
        qemu-system-riscv64 \
        device-tree-compiler
fi

echo ""
echo "✅ Installation complete!"
echo ""
echo "Next steps:"
echo "  cd /home/jb/Desktop/ele-desk+cal/TEAR-IX"
echo "  lb config  # Initialize live-build config"
echo "  make iso   # Build ISO"