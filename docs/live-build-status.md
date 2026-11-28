# TEAR-IX live-build Integration Status

## Summary

**live-build integration is currently BLOCKED** by a known Ubuntu 22.04 bug in the `linux-firmware` package.

## The Problem

Ubuntu 22.04's `linux-firmware` package (version 20220329.git681281e4-0ubuntu3.12) has broken dependencies on sub-packages that don't exist in the repository:

```
linux-firmware-xilinx-ap1302
dahdi-firmware-nonfree
linux-firmware-xilinx-vcu
bluez-firmware
firmware-ast
nouveau-firmware
libfishcamp1
libsbigudrv2
prism2-usb-firmware-installer
ixo-usb-jtag
firmware-ath9k-htc
indi-dsi
hdmi2usb-fx2-firmware
```

When live-build attempts to install a kernel package (required for any live system), it pulls `linux-firmware` as a hard dependency, which then fails because these sub-packages are missing from the Ubuntu 22.04 repositories.

## Why live-build Can't Work Around This

live-build's architecture executes package installation in this order:

1. `lb_chroot_early_hooks` - Custom hooks run here
2. `lb_chroot_package-lists install` - Package lists queued
3. `lb_chroot_install-packages install` - **Packages installed here (kernel + linux-firmware fails)**

Hooks in `lb_chroot_early_hooks` can install dummy packages via `dpkg -i` or `apt-get install ./package.deb`, but **apt's dependency resolver during step 3 does not recognize these locally-installed packages as satisfying dependencies**. The dummy packages' `Provides:` fields are ignored by the dependency resolver.

## Attempted Workarounds (All Failed)

| Approach | Result |
|----------|--------|
| Dummy `linux-firmware` package in early hook | Not recognized by dependency resolver |
| Individual dummy packages for each sub-package | Not recognized |
| Single super-dummy package with `Provides:` for all 14 packages | Not recognized |
| `apt-mark hold` on problematic packages | Ignored during dependency resolution |
| `apt-get install --no-install-recommends` | `linux-firmware` is a hard Depends, not Recommends |
| Pinning/preferences file | Not applied early enough |

## Current Solution

**Use the manual build script** (`iso/scripts/build_iso.sh`) which:
- Avoids live-build entirely
- Creates a minimal bootable ISO with BusyBox init
- Uses GRUB EFI directly
- Works reliably for headless/server variant

## Future Options

1. **Wait for Ubuntu to fix `linux-firmware`** - Report bug, use proposed/backports when fixed
2. **Use Ubuntu 24.04 (Noble) as base** - May have fixed firmware package
3. **Custom kernel build** - Build kernel without `linux-firmware` dependency
4. **External firmware package** - Host fixed `linux-firmware` in local repo

## Files

- `iso/config/auto/config` - live-build configuration (kept for future)
- `iso/config/hooks/0000-dummy-firmware.hook.chroot` - Last attempt hook
- `iso/scripts/build_iso.sh` - **Working manual build script (use this)**
- `Makefile` - Defaults to manual build, `lb-config` target for experimentation

## Building

```bash
# Working manual build (default)
make iso              # or: make iso VARIANT=headless
make iso VARIANT=gui  # GUI variant (needs kernel fix)
make iso VARIANT=minimal

# Experimental live-build (currently broken)
make lb-config        # Initialize live-build config
# Then manually fix linux-firmware before: lb build
```