#!/bin/bash
set -euo pipefail

# TEAR-IX GUI Variant Builder
# Creates proper live system: squashfs rootfs + initramfs with live-boot

WORKDIR="/home/jb/Desktop/ele-desk+cal/TEAR-IX/iso/build"
CHROOT_DIR="$WORKDIR/chroot-gui"
ISO_ROOT="$WORKDIR/iso-root-gui"
LIVE_DIR="$ISO_ROOT/live"

echo "=== TEAR-IX GUI Variant Build ==="

# Clean previous builds
echo "Cleaning..."
rm -rf "$CHROOT_DIR" "$ISO_ROOT"
mkdir -p "$CHROOT_DIR" "$LIVE_DIR"

# 1. Bootstrap base system
echo "Bootstrapping Ubuntu Jammy..."
debootstrap --arch=amd64 --variant=minbase jammy "$CHROOT_DIR" http://archive.ubuntu.com/ubuntu/

# 2. Configure apt
cat > "$CHROOT_DIR/etc/apt/sources.list" <<'EOF'
deb http://archive.ubuntu.com/ubuntu jammy main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu jammy-security main restricted universe multiverse
EOF

# 3. Install kernel, live-boot, and desktop packages
echo "Installing packages..."
cat > "$CHROOT_DIR/install_pkgs.sh" <<'INSTALL_EOF'
#!/bin/bash
set -euo pipefail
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
    gtk2-engines-pixbuf
apt-get clean
rm -rf /var/lib/apt/lists/*
INSTALL_EOF
chmod +x "$CHROOT_DIR/install_pkgs.sh"

# Run in chroot
mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /sys "$CHROOT_DIR/sys"
mount --bind /proc "$CHROOT_DIR/proc"
cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"

chroot "$CHROOT_DIR" /install_pkgs.sh

# 4. Configure live user
echo "Configuring live user..."
cat > "$CHROOT_DIR/setup_user.sh" <<'USER_EOF'
#!/bin/bash
set -euo pipefail
# Create live user with passwordless sudo
useradd -m -s /bin/bash -G sudo,video,audio,plugdev,netdev live
echo "live:live" | chpasswd
echo "live ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/live

# Configure autologin for LightDM
mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm.conf.d/50-autologin.conf <<'LIGHTDM_EOF'
[Seat:*]
autologin-user=live
autologin-user-timeout=0
user-session=xfce
greeter-session=lightdm-gtk-greeter
LIGHTDM_EOF

# Configure LightDM GTK greeter
cat > /etc/lightdm/lightdm-gtk-greeter.conf <<'GREETER_EOF'
[greeter]
background=/usr/share/backgrounds/tear-ix-wallpaper.png
theme-name=TEAR-IX
icon-theme-name=Adwaita
font-name=DejaVu Sans 10
xft-antialias=true
xft-hintstyle=hintslight
xft-rgba=rgb
show-indicators=~host;~spacer;~clock;~spacer;~layout;~session;~a11y;~power
clock-format=%H:%M
panel-position=bottom
GREETER_EOF

# Set default target to graphical
systemctl set-default graphical.target
systemctl enable lightdm
systemctl enable NetworkManager
USER_EOF
chmod +x "$CHROOT_DIR/setup_user.sh"
chroot "$CHROOT_DIR" /setup_user.sh

# 5. Add TEAR-IX branding
echo "Adding TEAR-IX branding..."
mkdir -p "$CHROOT_DIR/usr/share/backgrounds"
mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-2.0"
mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-3.0"
mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-4.0"
mkdir -p "$CHROOT_DIR/usr/share/themes/TEAR-IX/xfwm4"

# Wallpaper (Gold/Crimson/Tan/Purple gradient)
cat > "$CHROOT_DIR/usr/share/backgrounds/tear-ix-wallpaper.svg" <<'SVG_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<svg width="1920" height="1080" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <linearGradient id="tear-gradient" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" style="stop-color:#9370DB;stop-opacity:1" />
      <stop offset="25%" style="stop-color:#DC143C;stop-opacity:1" />
      <stop offset="50%" style="stop-color:#D2B48C;stop-opacity:1" />
      <stop offset="75%" style="stop-color:#FFCC00;stop-opacity:1" />
      <stop offset="100%" style="stop-color:#FFD700;stop-opacity:1" />
    </linearGradient>
  </defs>
  <rect width="100%" height="100%" fill="url(#tear-gradient)"/>
  <text x="50%" y="50%" dominant-baseline="middle" text-anchor="middle" 
        font-family="DejaVu Sans" font-size="72" font-weight="bold" fill="#FFFFFF" 
        stroke="#000000" stroke-width="2">TEAR-IX</text>
  <text x="50%" y="60%" dominant-baseline="middle" text-anchor="middle" 
        font-family="DejaVu Sans" font-size="24" fill="#FFFFFF" 
        stroke="#000000" stroke-width="1">Version 00.00 — Jammy Jelly</text>
</svg>
SVG_EOF

# Convert SVG to PNG for LightDM
chroot "$CHROOT_DIR" apt-get update && chroot "$CHROOT_DIR" apt-get install -y --no-install-recommends librsvg2-bin 2>/dev/null
chroot "$CHROOT_DIR" rsvg-convert -w 1920 -h 1080 /usr/share/backgrounds/tear-ix-wallpaper.svg -o /usr/share/backgrounds/tear-ix-wallpaper.png 2>/dev/null || true

# GTK-3 theme (TEAR-IX colors)
cat > "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-3.0/gtk.css" <<'GTK3_EOF'
@define-color tear_gold #FFCC00;
@define-color tear_crimson #DC143C;
@define-color tear_tan #D2B48C;
@define-color tear_purple #9370DB;
@define-color tear_gold_light #FFD700;
@define-color tear_bg #1a1a2e;
@define-color tear_fg #f5f5f5;
@define-color tear_base #16213e;
@define-color tear_text #ffffff;
@define-color tear_selected_bg #DC143C;
@define-color tear_selected_fg #ffffff;
@define-color tear_insensitive_bg #2a2a4a;
@define-color tear_insensitive_fg #888888;

* {
    background-color: @tear_bg;
    color: @tear_fg;
}

window, .window {
    background-color: @tear_bg;
}

headerbar {
    background-color: @tear_purple;
    color: @tear_gold;
    border-bottom: 2px solid @tear_crimson;
}

headerbar button {
    background-color: transparent;
    color: @tear_gold;
    border: 1px solid @tear_crimson;
}

headerbar button:hover {
    background-color: @tear_crimson;
    color: @tear_gold;
}

button {
    background-color: @tear_base;
    color: @tear_gold;
    border: 1px solid @tear_crimson;
    border-radius: 4px;
    padding: 6px 12px;
}

button:hover {
    background-color: @tear_crimson;
    color: @tear_gold;
    border-color: @tear_gold;
}

button:active {
    background-color: @tear_gold;
    color: @tear_bg;
}

entry, spinbutton, combobox, textview {
    background-color: @tear_base;
    color: @tear_text;
    border: 1px solid @tear_crimson;
    border-radius: 4px;
}

entry:focus, spinbutton:focus, combobox:focus, textview:focus {
    border-color: @tear_gold;
    box-shadow: 0 0 4px @tear_gold;
}

scrollbar {
    background-color: @tear_bg;
}

scrollbar slider {
    background-color: @tear_crimson;
    border-radius: 4px;
    min-width: 10px;
    min-height: 10px;
}

scrollbar slider:hover {
    background-color: @tear_gold;
}

menu, .menu {
    background-color: @tear_base;
    border: 1px solid @tear_crimson;
}

menuitem {
    background-color: transparent;
    color: @tear_fg;
}

menuitem:hover {
    background-color: @tear_crimson;
    color: @tear_gold;
}

toolbar {
    background-color: @tear_purple;
    border-bottom: 1px solid @tear_crimson;
}

notebook {
    background-color: @tear_bg;
}

notebook header {
    background-color: @tear_base;
    border: 1px solid @tear_crimson;
}

notebook tab {
    background-color: @tear_base;
    color: @tear_tan;
    border: 1px solid @tear_crimson;
    padding: 8px 16px;
}

notebook tab:checked {
    background-color: @tear_crimson;
    color: @tear_gold;
}

paned > separator {
    background-color: @tear_crimson;
}

.frame, .frame > label {
    border: 1px solid @tear_crimson;
    background-color: @tear_base;
}

scale {
    background-color: transparent;
}

scale slider {
    background-color: @tear_gold;
    border: 2px solid @tear_crimson;
}

progressbar {
    background-color: @tear_base;
    border: 1px solid @tear_crimson;
}

progressbar trough {
    background-color: @tear_crimson;
}
GTK3_EOF

# GTK-2 theme
cat > "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-2.0/gtkrc" <<'GTK2_EOF'
gtk-color-scheme = "base_color:#16213e\nfg_color:#f5f5f5\ntooltip_fg_color:#ffffff\nselected_bg_color:#DC143C\nselected_fg_color:#ffffff\ntext_color:#ffffff\nbg_color:#1a1a2e\ntooltip_bg_color:#2a2a4a\nlink_color:#FFCC00"

gtk-icon-theme-name = "Adwaita"
gtk-font-name = "DejaVu Sans 10"
gtk-toolbar-style = GTK_TOOLBAR_ICONS
gtk-toolbar-icon-size = GTK_ICON_SIZE_LARGE_TOOLBAR
gtk-button-images = 1
gtk-menu-images = 1
gtk-enable-event-sounds = 1
gtk-enable-input-feedback-sounds = 1
gtk-xft-antialias = 1
gtk-xft-hinting = 1
gtk-xft-hintstyle = "hintslight"
gtk-xft-rgba = "rgb"

style "tear-default" {
    bg[NORMAL] = "#1a1a2e"
    bg[PRELIGHT] = "#2a2a4a"
    bg[ACTIVE] = "#DC143C"
    bg[SELECTED] = "#DC143C"
    bg[INSENSITIVE] = "#16213e"
    
    fg[NORMAL] = "#f5f5f5"
    fg[PRELIGHT] = "#FFCC00"
    fg[ACTIVE] = "#FFCC00"
    fg[SELECTED] = "#ffffff"
    fg[INSENSITIVE] = "#888888"
    
    base[NORMAL] = "#16213e"
    base[PRELIGHT] = "#1a1a2e"
    base[ACTIVE] = "#DC143C"
    base[SELECTED] = "#DC143C"
    base[INSENSITIVE] = "#1a1a2e"
    
    text[NORMAL] = "#ffffff"
    text[PRELIGHT] = "#ffffff"
    text[ACTIVE] = "#ffffff"
    text[SELECTED] = "#ffffff"
    text[INSENSITIVE] = "#888888"
    
    engine "murrine" {
        roundness = 4
        contrast = 1.0
        border_shades = { 0.8, 0.6 }
        gradient_shades = { 1.0, 1.0, 1.0, 1.0 }
        lightborderstyle = 1
        lightborder_shade = 1.2
        darkborder_shade = 0.8
    }
}

style "tear-button" {
    bg[NORMAL] = "#16213e"
    bg[PRELIGHT] = "#DC143C"
    bg[ACTIVE] = "#FFCC00"
    bg[SELECTED] = "#DC143C"
    bg[INSENSITIVE] = "#1a1a2e"
    
    fg[NORMAL] = "#FFCC00"
    fg[PRELIGHT] = "#FFCC00"
    fg[ACTIVE] = "#1a1a2e"
    fg[SELECTED] = "#ffffff"
    fg[INSENSITIVE] = "#888888"
    
    engine "murrine" {
        roundness = 4
    }
}

style "tear-header" {
    bg[NORMAL] = "#9370DB"
    fg[NORMAL] = "#FFCC00"
    font_name = "DejaVu Sans Bold 11"
}

style "tear-scroll" {
    bg[NORMAL] = "#1a1a2e"
    base[NORMAL] = "#DC143C"
}

widget_class "*" style "tear-default"
class "GtkButton" style "tear-button"
class "GtkHeaderBar" style "tear-header"
widget_class "*Scrollbar*" style "tear-scroll"
GTK2_EOF

# GTK-4 theme
cp "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-3.0/gtk.css" "$CHROOT_DIR/usr/share/themes/TEAR-IX/gtk-4.0/gtk.css"

# XFWM4 theme
cat > "$CHROOT_DIR/usr/share/themes/TEAR-IX/xfwm4/themerc" <<'XFWM_EOF'
# TEAR-IX XFWM4 Theme
button_offset=0
button_spacing=2
full_width_title=true
title_shadow_active=false
title_shadow_inactive=false
title_horizontal_offset=10
title_vertical_offset_active=2
title_vertical_offset_inactive=2

# Colors
active_text_color=#FFCC00
inactive_text_color=#D2B48C
active_text_shadow_color=#000000
inactive_text_shadow_color=#000000

active_border_color=#DC143C
inactive_border_color=#9370DB
active_color_1=#1a1a2e
active_color_2=#16213e
active_hilight_1=#DC143C
active_hilight_2=#FFCC00
active_midlight_1=#D2B48C
active_midlight_2=#FFD700
active_shadow_1=#000000
active_shadow_2=#000000

inactive_color_1=#1a1a2e
inactive_color_2=#16213e
inactive_hilight_1=#9370DB
inactive_hilight_2=#D2B48C
inactive_midlight_1=#D2B48C
inactive_midlight_2=#D2B48C
inactive_shadow_1=#000000
inactive_shadow_2=#000000

# Button layout
button_layout=O|SHMC
XFWM_EOF

# 6. Configure XFCE for live user
echo "Configuring XFCE..."
mkdir -p "$CHROOT_DIR/home/live/.config/xfce4/xfconf/xfce-perchannel-xml"
cat > "$CHROOT_DIR/home/live/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml" <<'XSETTINGS_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="TEAR-IX"/>
    <property name="IconThemeName" type="string" value="Adwaita"/>
    <property name="FontName" type="string" value="DejaVu Sans 10"/>
    <property name="CursorThemeName" type="string" value="Adwaita"/>
    <property name="CursorThemeSize" type="int" value="24"/>
    <property name="DoubleClickTime" type="int" value="250"/>
    <property name="DoubleClickDistance" type="int" value="5"/>
    <property name="DndDragThreshold" type="int" value="8"/>
    <property name="SoundThemeName" type="string" value="freedesktop"/>
    <property name="EnableEventSounds" type="bool" value="true"/>
    <property name="EnableInputFeedbackSounds" type="bool" value="true"/>
  </property>
  <property name="Xft" type="empty">
    <property name="Antialias" type="int" value="1"/>
    <property name="Hinting" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
    <property name="DPI" type="int" value="96"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="CursorThemeName" type="string" value="Adwaita"/>
    <property name="CursorThemeSize" type="int" value="24"/>
    <property name="ToolbarStyle" type="int" value="3"/>
    <property name="ToolbarIconSize" type="int" value="3"/>
    <property name="ButtonImages" type="bool" value="true"/>
    <property name="MenuImages" type="bool" value="true"/>
    <property name="EnableEventSounds" type="bool" value="true"/>
    <property name="EnableInputFeedbackSounds" type="bool" value="true"/>
    <property name="FontName" type="string" value="DejaVu Sans 10"/>
    <property name="FontconfigTimestamp" type="string" value=""/>
    <property name="IconSizes" type="string" value=""/>
    <property name="ColorPalette" type="string" value=""/>
    <property name="CustomColorPalette" type="bool" value="false"/>
  </property>
</channel>
XSETTINGS_EOF

# Panel config
mkdir -p "$CHROOT_DIR/home/live/.config/xfce4/panel"
cat > "$CHROOT_DIR/home/live/.config/xfce4/panel/default.xml" <<'PANEL_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="panels" type="empty">
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=6;x=960;y=1070"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="length" type="uint" value="100"/>
      <property name="length-adjust" type="bool" value="true"/>
      <property name="size" type="uint" value="36"/>
      <property name="autohide-behavior" type="uint" value="0"/>
      <property name="enter-opacity" type="uint" value="99"/>
      <property name="leave-opacity" type="uint" value="99"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="array" type="int" value="26;26;46;200"/>
      <property name="border-color-rgba" type="array" type="int" value="220;20;60;255"/>
      <property name="span-monitors" type="bool" value="false"/>
      <property name="monitor" type="int" value="0"/>
      <property name="plugin-ids" type="array" type="int" value="1;2;3;4;5;6;7;8;9;10"/>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="empty">
      <property name="whiskermenu" type="empty">
        <property name="button-title" type="string" value="TEAR-IX"/>
        <property name="button-icon" type="string" value="start-here"/>
        <property name="hover-icon" type="bool" value="true"/>
        <property name="icon-size" type="uint" value="24"/>
      </property>
    </property>
    <property name="plugin-2" type="empty">
      <property name="separator" type="empty">
        <property name="style" type="uint" value="0"/>
        <property name="expand" type="bool" value="false"/>
      </property>
    </property>
    <property name="plugin-3" type="empty">
      <property name="tasklist" type="empty">
        <property name="show-only-minimized" type="bool" value="false"/>
        <property name="show-handle" type="bool" value="false"/>
        <property name="flat-buttons" type="bool" value="true"/>
        <property name="switch-workspace" type="bool" value="true"/>
        <property name="include-all-workspaces" type="bool" value="false"/>
        <property name="show-wireframes" type="bool" value="true"/>
        <property name="show-tooltips" type="bool" value="true"/>
        <property name="sort-order" type="uint" value="2"/>
        <property name="grouping" type="uint" value="0"/>
        <property name="middle-click" type="uint" value="0"/>
        <property name="show-labels" type="bool" value="true"/>
        <property name="max-button-length" type="uint" value="200"/>
      </property>
    </property>
    <property name="plugin-4" type="empty">
      <property name="separator" type="empty">
        <property name="style" type="uint" value="1"/>
        <property name="expand" type="bool" value="true"/>
      </property>
    </property>
    <property name="plugin-5" type="empty">
      <property name="systray" type="empty">
        <property name="names-visible" type="array" type="string" value="nm-applet;pulseaudio;xfce4-power-manager"/>
        <property name="hidden-items" type="array" type="string" value=""/>
        <property name="icon-size" type="uint" value="20"/>
        <property name="square-icons" type="bool" value="false"/>
      </property>
    </property>
    <property name="plugin-6" type="empty">
      <property name="separator" type="empty">
        <property name="style" type="uint" value="0"/>
        <property name="expand" type="bool" value="false"/>
      </property>
    </property>
    <property name="plugin-7" type="empty">
      <property name="pulseaudio" type="empty"/>
    </property>
    <property name="plugin-8" type="empty">
      <property name="separator" type="empty">
        <property name="style" type="uint" value="0"/>
        <property name="expand" type="bool" value="false"/>
      </property>
    </property>
    <property name="plugin-9" type="empty">
      <property name="clock" type="empty">
        <property name="format" type="string" value="%H:%M"/>
        <property name="mode" type="uint" value="0"/>
        <property name="tooltip-format" type="string" value="%A, %B %d, %Y"/>
      </property>
    </property>
    <property name="plugin-10" type="empty">
      <property name="actions" type="empty">
        <property name="appearance" type="uint" value="1"/>
        <property name="items" type="array" type="string" value="logout;restart;shutdown;suspend;hibernate;lock-screen;switch-user"/>
      </property>
    </property>
  </property>
  <property name="external-items" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-3" type="string" value="tasklist"/>
    <property name="plugin-5" type="string" value="systray"/>
    <property name="plugin-7" type="string" value="pulseaudio"/>
    <property name="plugin-9" type="string" value="clock"/>
    <property name="plugin-10" type="string" value="actions"/>
  </property>
</channel>
PANEL_EOF

chroot "$CHROOT_DIR" chown -R live:live /home/live/.config

# 7. Clean up
chroot "$CHROOT_DIR" rm -f /install_pkgs.sh /setup_user.sh
chroot "$CHROOT_DIR" apt-get clean
chroot "$CHROOT_DIR" rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Unmount
umount "$CHROOT_DIR/dev"
umount "$CHROOT_DIR/sys"
umount "$CHROOT_DIR/proc"

echo "Chroot built successfully"

# 8. Create squashfs
echo "Creating squashfs..."
mksquashfs "$CHROOT_DIR" "$LIVE_DIR/filesystem.squashfs" -comp xz -b 1M -noappend

# 9. Create initramfs with live-boot
echo "Creating initramfs..."
# Copy kernel
KERNEL_VER=$(ls "$CHROOT_DIR/boot/vmlinuz-"*)
cp "$KERNEL_VER" "$LIVE_DIR/vmlinuz"

# Create initramfs using live-boot
cat > "$WORKDIR/create_initramfs.sh" <<'INITRAMFS_EOF'
#!/bin/bash
set -euo pipefail
WORKDIR="/home/jb/Desktop/ele-desk+cal/TEAR-IX/iso/build"
CHROOT_DIR="$WORKDIR/chroot-gui"
LIVE_DIR="$WORKDIR/iso-root-gui/live"

# Use the chroot's update-initramfs to create live-boot initramfs
mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /sys "$CHROOT_DIR/sys"
mount --bind /proc "$CHROOT_DIR/proc"
cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf"

KERNEL_VER=$(basename $(ls "$CHROOT_DIR/boot/vmlinuz-"*))
chroot "$CHROOT_DIR" update-initramfs -c -k "$KERNEL_VER"

# Copy the generated initramfs
cp "$CHROOT_DIR/boot/initrd.img-$KERNEL_VER" "$LIVE_DIR/initrd.img"

umount "$CHROOT_DIR/dev"
umount "$CHROOT_DIR/sys"
umount "$CHROOT_DIR/proc"
INITRAMFS_EOF
chmod +x "$WORKDIR/create_initramfs.sh"
bash "$WORKDIR/create_initramfs.sh"

# 10. Create GRUB config with GUI entry
echo "Creating GRUB config..."
mkdir -p "$ISO_ROOT/boot/grub"
cat > "$ISO_ROOT/boot/grub/grub.cfg" <<'GRUB_EOF'
set default=0
set timeout=10
set gfxmode=1920x1080
set gfxpayload=keep
insmod all_video
insmod png
insmod gfxterm

# TEAR-IX color theme
set color_normal=yellow/black
set color_highlight=red/yellow
set menu_color_normal=yellow/black
set menu_color_highlight=red/yellow

background_image /boot/grub/tear-ix-background.png

menuentry "TEAR-IX GUI (XFCE Desktop)" --id=gui {
    echo "Loading TEAR-IX GUI..."
    linux /live/vmlinuz boot=live components quiet splash username=live hostname=tear-ix
    initrd /live/initrd.img
}

menuentry "TEAR-IX GUI (Safe Mode)" --id=gui-safe {
    echo "Loading TEAR-IX GUI Safe Mode..."
    linux /live/vmlinuz boot=live components nomodeset username=live hostname=tear-ix
    initrd /live/initrd.img
}

menuentry "TEAR-IX Headless (BusyBox Shell)" --id=headless {
    echo "Loading TEAR-IX Headless..."
    linux /live/vmlinuz-headless boot=live components quiet
    initrd /live/initrd-headless
}

submenu "Advanced Options" {
    menuentry "TEAR-IX GUI (Debug)" --id=gui-debug {
        linux /live/vmlinuz boot=live components debug username=live hostname=tear-ix
        initrd /live/initrd.img
    }
    menuentry "TEAR-IX GUI (Recovery)" --id=gui-recovery {
        linux /live/vmlinuz boot=live components single username=live hostname=tear-ix
        initrd /live/initrd.img
    }
}
GRUB_EOF

# Copy headless kernel/initrd for fallback
cp "$WORKDIR/iso-root/live/vmlinuz" "$LIVE_DIR/vmlinuz-headless" 2>/dev/null || true
cp "$WORKDIR/iso-root/live/initrd" "$LIVE_DIR/initrd-headless" 2>/dev/null || true

# GRUB background
cat > "$ISO_ROOT/boot/grub/tear-ix-background.png" <<'PNG_EOF'
iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==
PNG_EOF

# 11. Build ISO
echo "Building ISO..."
cd "$WORKDIR"
xorriso -as mkisofs \
    -iso-level 3 \
    -full-iso9660-filenames \
    -volid "TEAR-IX-jammy-amd64" \
    -eltorito-boot boot/grub/efi.img \
    -no-emul-boot \
    -boot-load-size 4 \
    -boot-info-table \
    --efi-boot boot/grub/efi.img \
    -efi-boot-part \
    --efi-boot-image \
    --protective-msdos-label \
    -output "$WORKDIR/tear-ix-gui.iso" \
    "$ISO_ROOT"

echo "=== Build Complete ==="
echo "ISO: $WORKDIR/tear-ix-gui.iso"
ls -lh "$WORKDIR/tear-ix-gui.iso"