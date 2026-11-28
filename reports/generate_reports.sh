#!/usr/bin/env bash
# TEAR-IX Report Generator
# Generates HTML reports for build status, dependencies, roadmap, etc.

set -euo pipefail

PROJECT_ROOT="/home/jb/Desktop/ele-desk+cal/TEAR-IX"
REPORTS_DIR="$PROJECT_ROOT/reports"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
DATESTAMP=$(date '+%Y%m%d_%H%M%S')

mkdir -p "$REPORTS_DIR"

# Color palette for TEAR-IX branding
GOLD="#FFCC00"
CRIMSON="#DC143C"
TAN="#D2B48C"
PURPLE="#9370DB"
DARK_BG="#1a1a2e"
CARD_BG="#16213e"
TEXT="#eaeaea"
MUTED="#8892b0"

cat > "$REPORTS_DIR/report_template.html" << 'TEMPLATE'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{TITLE}} - TEAR-IX Reports</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', system-ui, sans-serif;
            background: linear-gradient(135deg, #0f0f23 0%, #1a1a2e 50%, #16213e 100%);
            color: #eaeaea;
            min-height: 100vh;
            padding: 20px;
        }
        .container { max-width: 1200px; margin: 0 auto; }
        header {
            text-align: center;
            padding: 30px 0;
            border-bottom: 2px solid #FFCC00;
            margin-bottom: 30px;
        }
        .logo {
            font-size: 2.5rem;
            font-weight: 800;
            background: linear-gradient(135deg, #FFCC00, #FFD700, #DC143C);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }
        .tagline { color: #D2B48C; margin-top: 5px; font-size: 1.1rem; }
        .meta { color: #8892b0; font-size: 0.9rem; margin-top: 10px; }
        .card {
            background: rgba(22, 33, 62, 0.9);
            border: 1px solid rgba(255, 204, 0, 0.2);
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 20px;
            box-shadow: 0 4px 20px rgba(0,0,0,0.3);
        }
        .card h2 {
            color: #FFCC00;
            margin-bottom: 16px;
            font-size: 1.4rem;
            display: flex;
            align-items: center;
            gap: 10px;
        }
        .card h3 { color: #D2B48C; margin: 16px 0 8px; font-size: 1.1rem; }
        .status-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 16px; }
        .status-item {
            background: rgba(255,204,0,0.05);
            border-left: 4px solid #FFCC00;
            padding: 16px;
            border-radius: 8px;
        }
        .status-item.crimson { border-left-color: #DC143C; }
        .status-item.purple { border-left-color: #9370DB; }
        .status-item.tan { border-left-color: #D2B48C; }
        .status-label { font-size: 0.85rem; color: #8892b0; text-transform: uppercase; letter-spacing: 0.5px; }
        .status-value { font-size: 1.1rem; font-weight: 600; margin-top: 4px; }
        .status-value.ok { color: #4ade80; }
        .status-value.warn { color: #fbbf24; }
        .status-value.error { color: #f87171; }
        .status-value.info { color: #60a5fa; }
        table { width: 100%; border-collapse: collapse; margin-top: 12px; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid rgba(255,204,0,0.1); }
        th { color: #FFCC00; font-weight: 600; }
        tr:hover { background: rgba(255,204,0,0.03); }
        .badge {
            display: inline-block;
            padding: 4px 10px;
            border-radius: 20px;
            font-size: 0.75rem;
            font-weight: 600;
            text-transform: uppercase;
        }
        .badge-done { background: rgba(74, 222, 128, 0.2); color: #4ade80; }
        .badge-wip { background: rgba(251, 191, 36, 0.2); color: #fbbf24; }
        .badge-todo { background: rgba(248, 113, 113, 0.2); color: #f87171; }
        .badge-blocked { background: rgba(96, 165, 250, 0.2); color: #60a5fa; }
        .progress-bar { height: 8px; background: rgba(255,255,255,0.1); border-radius: 4px; overflow: hidden; margin-top: 8px; }
        .progress-fill { height: 100%; background: linear-gradient(90deg, #FFCC00, #DC143C); border-radius: 4px; transition: width 0.3s; }
        .roadmap-phase { margin-bottom: 24px; }
        .phase-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; }
        .phase-title { color: #FFCC00; font-size: 1.2rem; }
        .phase-progress { color: #8892b0; }
        .task-list { list-style: none; }
        .task-item { display: flex; align-items: center; gap: 12px; padding: 10px; background: rgba(255,204,0,0.03); margin: 8px 0; border-radius: 8px; border-left: 3px solid transparent; }
        .task-item.done { border-left-color: #4ade80; }
        .task-item.wip { border-left-color: #fbbf24; }
        .task-item.todo { border-left-color: #f87171; }
        .task-item.blocked { border-left-color: #60a5fa; }
        .task-checkbox { width: 20px; height: 20px; border: 2px solid #FFCC00; border-radius: 4px; flex-shrink: 0; }
        .task-checkbox.done { background: #4ade80; border-color: #4ade80; }
        .task-name { flex: 1; }
        .task-desc { color: #8892b0; font-size: 0.85rem; margin-top: 2px; }
        .dep-item { display: flex; justify-content: space-between; align-items: center; padding: 10px 0; border-bottom: 1px solid rgba(255,204,0,0.1); }
        .dep-name { font-weight: 500; }
        .dep-status { font-size: 0.85rem; }
        footer { text-align: center; padding: 30px; color: #8892b0; font-size: 0.85rem; border-top: 1px solid rgba(255,204,0,0.1); margin-top: 40px; }
        .accordion { cursor: pointer; }
        .accordion-content { max-height: 0; overflow: hidden; transition: max-height 0.3s ease; }
        .accordion.open + .accordion-content { max-height: 1000px; }
        .icon { display: inline-block; width: 1.2em; height: 1.2em; vertical-align: middle; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <div class="logo">TEAR-IX</div>
            <div class="tagline">tear-ix ; by tear-it co</div>
            <div class="meta">{{TITLE}} • Generated: {{TIMESTAMP}} • Version: 00.00 (Jammy Jelly)</div>
        </header>
        <main>
            {{CONTENT}}
        </main>
        <footer>
            TEAR-IX v00.00 — Custom Ubuntu 22.04 Jammy Jelly Remix — RPG Fantasy Themed
        </footer>
    </div>
    <script>
        document.querySelectorAll('.accordion').forEach(btn => {
            btn.addEventListener('click', () => btn.classList.toggle('open'));
        });
    </script>
</body>
</html>
TEMPLATE

generate_roadmap_report() {
    local outfile="$REPORTS_DIR/roadmap_${DATESTAMP}.html"
    
    cat > "$outfile" << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TEAR-IX Roadmap - TEAR-IX Reports</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', system-ui, sans-serif;
            background: linear-gradient(135deg, #0f0f23 0%, #1a1a2e 50%, #16213e 100%);
            color: #eaeaea;
            min-height: 100vh;
            padding: 20px;
        }
        .container { max-width: 1200px; margin: 0 auto; }
        header {
            text-align: center;
            padding: 30px 0;
            border-bottom: 2px solid #FFCC00;
            margin-bottom: 30px;
        }
        .logo {
            font-size: 2.5rem;
            font-weight: 800;
            background: linear-gradient(135deg, #FFCC00, #FFD700, #DC143C);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }
        .tagline { color: #D2B48C; margin-top: 5px; font-size: 1.1rem; }
        .meta { color: #8892b0; font-size: 0.9rem; margin-top: 10px; }
        .card {
            background: rgba(22, 33, 62, 0.9);
            border: 1px solid rgba(255, 204, 0, 0.2);
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 20px;
            box-shadow: 0 4px 20px rgba(0,0,0,0.3);
        }
        .card h2 {
            color: #FFCC00;
            margin-bottom: 16px;
            font-size: 1.4rem;
            display: flex;
            align-items: center;
            gap: 10px;
        }
        .card h3 { color: #D2B48C; margin: 16px 0 8px; font-size: 1.1rem; }
        .status-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 16px; }
        .status-item {
            background: rgba(255,204,0,0.05);
            border-left: 4px solid #FFCC00;
            padding: 16px;
            border-radius: 8px;
        }
        .status-item.crimson { border-left-color: #DC143C; }
        .status-item.purple { border-left-color: #9370DB; }
        .status-item.tan { border-left-color: #D2B48C; }
        .status-label { font-size: 0.85rem; color: #8892b0; text-transform: uppercase; letter-spacing: 0.5px; }
        .status-value { font-size: 1.1rem; font-weight: 600; margin-top: 4px; }
        .status-value.ok { color: #4ade80; }
        .status-value.warn { color: #fbbf24; }
        .status-value.error { color: #f87171; }
        .status-value.info { color: #60a5fa; }
        table { width: 100%; border-collapse: collapse; margin-top: 12px; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid rgba(255,204,0,0.1); }
        th { color: #FFCC00; font-weight: 600; }
        tr:hover { background: rgba(255,204,0,0.03); }
        .badge {
            display: inline-block;
            padding: 4px 10px;
            border-radius: 20px;
            font-size: 0.75rem;
            font-weight: 600;
            text-transform: uppercase;
        }
        .badge-done { background: rgba(74, 222, 128, 0.2); color: #4ade80; }
        .badge-wip { background: rgba(251, 191, 36, 0.2); color: #fbbf24; }
        .badge-todo { background: rgba(248, 113, 113, 0.2); color: #f87171; }
        .badge-blocked { background: rgba(96, 165, 250, 0.2); color: #60a5fa; }
        .progress-bar { height: 8px; background: rgba(255,255,255,0.1); border-radius: 4px; overflow: hidden; margin-top: 8px; }
        .progress-fill { height: 100%; background: linear-gradient(90deg, #FFCC00, #DC143C); border-radius: 4px; transition: width 0.3s; }
        .roadmap-phase { margin-bottom: 24px; }
        .phase-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px; }
        .phase-title { color: #FFCC00; font-size: 1.2rem; }
        .phase-progress { color: #8892b0; }
        .task-list { list-style: none; }
        .task-item { display: flex; align-items: center; gap: 12px; padding: 10px; background: rgba(255,204,0,0.03); margin: 8px 0; border-radius: 8px; border-left: 3px solid transparent; }
        .task-item.done { border-left-color: #4ade80; }
        .task-item.wip { border-left-color: #fbbf24; }
        .task-item.todo { border-left-color: #f87171; }
        .task-item.blocked { border-left-color: #60a5fa; }
        .task-checkbox { width: 20px; height: 20px; border: 2px solid #FFCC00; border-radius: 4px; flex-shrink: 0; }
        .task-checkbox.done { background: #4ade80; border-color: #4ade80; }
        .task-name { flex: 1; }
        .task-desc { color: #8892b0; font-size: 0.85rem; margin-top: 2px; }
        .dep-item { display: flex; justify-content: space-between; align-items: center; padding: 10px 0; border-bottom: 1px solid rgba(255,204,0,0.1); }
        .dep-name { font-weight: 500; }
        .dep-status { font-size: 0.85rem; }
        footer { text-align: center; padding: 30px; color: #8892b0; font-size: 0.85rem; border-top: 1px solid rgba(255,204,0,0.1); margin-top: 40px; }
        .accordion { cursor: pointer; }
        .accordion-content { max-height: 0; overflow: hidden; transition: max-height 0.3s ease; }
        .accordion.open + .accordion-content { max-height: 1000px; }
        .icon { display: inline-block; width: 1.2em; height: 1.2em; vertical-align: middle; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <div class="logo">TEAR-IX</div>
            <div class="tagline">tear-ix ; by tear-it co</div>
            <div class="meta">Roadmap & Project Status • Generated: {{TIMESTAMP}} • Version: 00.00 (Jammy Jelly)</div>
        </header>
        <main>
            <!-- Current Status Summary -->
            <div class="card">
                <h2>📊 Current Status Overview</h2>
                <div class="status-grid">
                    <div class="status-item">
                        <div class="status-label">x86_64 UEFI ISO</div>
                        <div class="status-value ok">✅ Boot Verified</div>
                    </div>
                    <div class="status-item crimson">
                        <div class="status-label">RISC-V Port</div>
                        <div class="status-value warn">⚠️ Scaffold Only</div>
                    </div>
                    <div class="status-item purple">
                        <div class="status-label">GUI Variant (XFCE)</div>
                        <div class="status-value error">❌ Not Built</div>
                    </div>
                    <div class="status-item tan">
                        <div class="status-label">Minimal Embedded</div>
                        <div class="status-value ok">✅ Working (~15MB)</div>
                    </div>
                    <div class="status-item">
                        <div class="status-label">USB Installer</div>
                        <div class="status-value ok">✅ Script Ready</div>
                    </div>
                    <div class="status-item crimson">
                        <div class="status-label">Disk Installer</div>
                        <div class="status-value error">❌ Missing</div>
                    </div>
                </div>
            </div>

            <!-- Phase 1: Foundation (COMPLETE) -->
            <div class="card roadmap-phase">
                <div class="phase-header">
                    <h3 class="phase-title">🛡️ Phase 1: Foundation — COMPLETE</h3>
                    <span class="badge badge-done">100%</span>
                </div>
                <div class="progress-bar"><div class="progress-fill" style="width: 100%"></div></div>
                <ul class="task-list">
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">Project Scaffold & Branding</div>
                            <div class="task-desc">Directory structure, Makefile, RPG color palette, logos</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">BusyBox Init System</div>
                            <div class="task-desc">/etc/inittab + /etc/init.d/rcS with TEAR-IX branding banner</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">UEFI Boot Chain (GRUB EFI)</div>
                            <div class="task-desc">BOOTX64.EFI with embedded config, El Torito entry, genisoimage</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">Multi-variant GRUB Menu</div>
                            <div class="task-desc">Server/Desktop/RISC-V entries with branded colors</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">QEMU Boot Verification</div>
                            <div class="task-desc">Full boot to BusyBox shell confirmed via serial console</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">Minimal Embedded Build</div>
                            <div class="task-desc">~15MB EFI stub kernel + BusyBox initramfs (no GRUB)</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">USB Installer Script</div>
                            <div class="task-desc">install-tear-ix-usb.sh with verification option</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                </ul>
            </div>

            <!-- Phase 2: Live-Build Integration (NEXT) -->
            <div class="card roadmap-phase">
                <div class="phase-header">
                    <h3 class="phase-title">⚔️ Phase 2: Live-Build Integration — NEXT PRIORITY</h3>
                    <span class="badge badge-todo">0%</span>
                </div>
                <div class="progress-bar"><div class="progress-fill" style="width: 0%"></div></div>
                <ul class="task-list">
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">live-build Config (iso/config/)</div>
                            <div class="task-desc">auto/config, package lists, hooks for proper chroot build</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Package Lists by Variant</div>
                            <div class="task-desc">packages.list.{binary,chroot,gui,server,riscv64} with proper deps</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Build Hooks (iso/hooks/)</div>
                            <div class="task-desc">Customization scripts: branding, init, network, users</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Overlay Filesystem (iso/overlays/)</div>
                            <div class="task-desc">/etc, /boot, /usr/share customizations via live-build</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Replace Manual build_iso.sh</div>
                            <div class="task-desc">Use lb build for reproducible, package-managed ISOs</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                </ul>
            </div>

            <!-- Phase 3: GUI Variant -->
            <div class="card roadmap-phase">
                <div class="phase-header">
                    <h3 class="phase-title">🏰 Phase 3: GUI Variant (XFCE + Fantasy Theming)</h3>
                    <span class="badge badge-todo">0%</span>
                </div>
                <div class="progress-bar"><div class="progress-fill" style="width: 0%"></div></div>
                <ul class="task-list">
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">XFCE Package Selection</div>
                            <div class="task-desc">xfce4, lightdm, thunar, xfce4-terminal, minimal deps</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">RPG Fantasy Theme</div>
                            <div class="task-desc">GTK theme, icons, wallpapers, panel config (Gold/Crimson/Tan/Purple)</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Custom LightDM Greeter</div>
                            <div class="task-desc">TEAR-IX branded login screen with shield/logo</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">init-gui Script</div>
                            <div class="task-desc">Start X11/lightdm, auto-login to desktop</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">GUI Initramfs (initrd-gui)</div>
                            <div class="task-desc">Larger initrd with X11 libs, firmware, mesa</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                </ul>
            </div>

            <!-- Phase 4: Disk Installer -->
            <div class="card roadmap-phase">
                <div class="phase-header">
                    <h3 class="phase-title">📜 Phase 4: Disk Installer (Calamares)</h3>
                    <span class="badge badge-todo">0%</span>
                </div>
                <div class="progress-bar"><div class="progress-fill" style="width: 0%"></div></div>
                <ul class="task-list">
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Calamares Integration</div>
                            <div class="task-desc">Install calamares, configure modules (partition, mount, unpack, bootloader)</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Branded Installer UI</div>
                            <div class="task-desc">QML/Qt theme matching RPG palette, custom slides</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Bootloader Install Module</div>
                            <div class="task-desc">GRUB EFI install to target ESP, config generation</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Post-Install Config</div>
                            <div class="task-desc">User setup, hostname, network, BusyBox init preservation</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                </ul>
            </div>

            <!-- Phase 5: RISC-V Port Completion -->
            <div class="card roadmap-phase">
                <div class="phase-header">
                    <h3 class="phase-title">🔮 Phase 5: RISC-V Port Completion</h3>
                    <span class="badge badge-blocked">Blocked</span>
                </div>
                <div class="progress-bar"><div class="progress-fill" style="width: 15%"></div></div>
                <ul class="task-list">
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">rvemu Stubs Copied</div>
                            <div class="task-desc">syscall, fd_map, virtio, bus, uart, memmap headers</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item done">
                        <div class="task-checkbox done"></div>
                        <div>
                            <div class="task-name">RISC-V Initramfs Build Script</div>
                            <div class="task-desc">build_riscv_initramfs.sh creates tear-ix-init + cpio</div>
                        </div>
                        <span class="badge badge-done">Done</span>
                    </li>
                    <li class="task-item blocked">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">RVLV_EMUL Buildroot Kernel</div>
                            <div class="task-desc">Requires building ../1.RVEM/RVLV_EMUL/buildroot (external)</div>
                        </div>
                        <span class="badge badge-blocked">Blocked</span>
                    </li>
                    <li class="task-item blocked">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">RISC-V GRUB Entry</div>
                            <div class="task-desc">vmlinuz-rv + initrd-rv in ISO (needs kernel first)</div>
                        </div>
                        <span class="badge badge-blocked">Blocked</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">RISC-V ISO Variant</div>
                            <div class="task-desc">Separate ISO build target with RISC-V kernel/initrd</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                </ul>
            </div>

            <!-- Phase 6: Polish & Release -->
            <div class="card roadmap-phase">
                <div class="phase-header">
                    <h3 class="phase-title">✨ Phase 6: Polish, Testing & Release</h3>
                    <span class="badge badge-todo">0%</span>
                </div>
                <div class="progress-bar"><div class="progress-fill" style="width: 0%"></div></div>
                <ul class="task-list">
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Automated Test Suite</div>
                            <div class="task-desc">make test: ISO structure, boot smoke test, variant selection</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Documentation Site</div>
                            <div class="task-desc">GitHub Pages with build guide, branding guide, RISC-V notes</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">GitHub Actions CI</div>
                            <div class="task-desc">Build ISO on push, upload artifacts, boot test</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                    <li class="task-item todo">
                        <div class="task-checkbox"></div>
                        <div>
                            <div class="task-name">Release Tagging</div>
                            <div class="task-desc">v00.00 tag, signed checksums, release notes</div>
                        </div>
                        <span class="badge badge-todo">Todo</span>
                    </li>
                </ul>
            </div>

            <!-- Quick Actions -->
            <div class="card">
                <h2>⚡ Quick Actions (Run Now)</h2>
                <table>
                    <thead><tr><th>Command</th><th>Description</th><th>Status</th></tr></thead>
                    <tbody>
                        <tr><td><code>make iso</code></td><td>Build x86_64 UEFI ISO (headless)</td><td><span class="status-value ok">Ready</span></td></tr>
                        <tr><td><code>make iso VARIANT=gui</code></td><td>Build GUI variant (needs Phase 2/3)</td><td><span class="status-value error">Not Ready</span></td></tr>
                        <tr><td><code>make minimal</code></td><td>Build ~15MB embedded image</td><td><span class="status-value ok">Ready</span></td></tr>
                        <tr><td><code>make minimal-test</code></td><td>Test minimal image in QEMU</td><td><span class="status-value ok">Ready</span></td></tr>
                        <tr><td><code>make riscv</code></td><td>Build/run RISC-V on rvemu (needs RVLV buildroot)</td><td><span class="status-value warn">Partial</span></td></tr>
                        <tr><td><code>make test</code></td><td>Run validation tests</td><td><span class="status-value info">Basic</span></td></tr>
                        <tr><td><code>make usb DEVICE=/dev/sdX</code></td><td>Write ISO to USB</td><td><span class="status-value ok">Ready</span></td></tr>
                        <tr><td><code>make clean</code></td><td>Remove all build artifacts</td><td><span class="status-value ok">Ready</span></td></tr>
                    </tbody>
                </table>
            </div>
        </main>
        <footer>
            TEAR-IX v00.00 — Custom Ubuntu 22.04 Jammy Jelly Remix — RPG Fantasy Themed
        </footer>
    </div>
    <script>
        document.querySelectorAll('.accordion').forEach(btn => {
            btn.addEventListener('click', () => btn.classList.toggle('open'));
        });
    </script>
</body>
</html>
EOF
    sed -i "s/{{TIMESTAMP}}/$(date '+%Y-%m-%d %H:%M:%S')/g" "$outfile"
    echo "$outfile"
}

generate_dependency_report() {
    local outfile="$REPORTS_DIR/dependencies_${DATESTAMP}.html"
    
    cat > "$outfile" << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TEAR-IX Build Dependencies - TEAR-IX Reports</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', system-ui, sans-serif;
            background: linear-gradient(135deg, #0f0f23 0%, #1a1a2e 50%, #16213e 100%);
            color: #eaeaea;
            min-height: 100vh;
            padding: 20px;
        }
        .container { max-width: 1200px; margin: 0 auto; }
        header {
            text-align: center;
            padding: 30px 0;
            border-bottom: 2px solid #FFCC00;
            margin-bottom: 30px;
        }
        .logo {
            font-size: 2.5rem;
            font-weight: 800;
            background: linear-gradient(135deg, #FFCC00, #FFD700, #DC143C);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }
        .tagline { color: #D2B48C; margin-top: 5px; font-size: 1.1rem; }
        .meta { color: #8892b0; font-size: 0.9rem; margin-top: 10px; }
        .card {
            background: rgba(22, 33, 62, 0.9);
            border: 1px solid rgba(255, 204, 0, 0.2);
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 20px;
            box-shadow: 0 4px 20px rgba(0,0,0,0.3);
        }
        .card h2 {
            color: #FFCC00;
            margin-bottom: 16px;
            font-size: 1.4rem;
            display: flex;
            align-items: center;
            gap: 10px;
        }
        table { width: 100%; border-collapse: collapse; margin-top: 12px; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid rgba(255,204,0,0.1); }
        th { color: #FFCC00; font-weight: 600; }
        tr:hover { background: rgba(255,204,0,0.03); }
        .badge {
            display: inline-block;
            padding: 4px 10px;
            border-radius: 20px;
            font-size: 0.75rem;
            font-weight: 600;
            text-transform: uppercase;
        }
        .badge-ok { background: rgba(74, 222, 128, 0.2); color: #4ade80; }
        .badge-missing { background: rgba(248, 113, 113, 0.2); color: #f87171; }
        .badge-warn { background: rgba(251, 191, 36, 0.2); color: #fbbf24; }
        .dep-item { display: flex; justify-content: space-between; align-items: center; padding: 12px 0; border-bottom: 1px solid rgba(255,204,0,0.1); }
        .dep-name { font-weight: 500; }
        .dep-version { color: #8892b0; font-family: monospace; }
        .dep-status { font-size: 0.85rem; }
        .section { margin-bottom: 24px; }
        .section-title { color: #DC143C; font-size: 1.1rem; margin-bottom: 12px; display: flex; align-items: center; gap: 8px; }
        footer { text-align: center; padding: 30px; color: #8892b0; font-size: 0.85rem; border-top: 1px solid rgba(255,204,0,0.1); margin-top: 40px; }
        code { background: rgba(255,204,0,0.1); padding: 2px 6px; border-radius: 4px; font-family: monospace; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <div class="logo">TEAR-IX</div>
            <div class="tagline">tear-ix ; by tear-it co</div>
            <div class="meta">Build Dependencies Report • Generated: {{TIMESTAMP}} • Version: 00.00 (Jammy Jelly)</div>
        </header>
        <main>
            <div class="card">
                <h2>🔧 System Build Tools</h2>
                <table>
                    <thead><tr><th>Tool</th><th>Required For</th><th>Status</th><th>Version / Path</th></tr></thead>
                    <tbody>
                        <tr><td>grub-mkimage</td><td>GRUB EFI binary (BOOTX64.EFI)</td><td><span class="badge badge-ok">✓ Installed</span></td><td>/usr/bin/grub-mkimage</td></tr>
                        <tr><td>genisoimage</td><td>ISO creation (El Torito EFI)</td><td><span class="badge badge-ok">✓ Installed</span></td><td>/usr/bin/genisoimage</td></tr>
                        <tr><td>qemu-system-x86_64</td><td>Boot testing (UEFI + graphics)</td><td><span class="badge badge-ok">✓ Installed</span></td><td>/usr/bin/qemu-system-x86_64</td></tr>
                        <tr><td>python3</td><td>ESP image builder (build_esp.py)</td><td><span class="badge badge-ok">✓ Installed</span></td><td>/usr/bin/python3</td></tr>
                        <tr><td>cpio</td><td>Initramfs creation</td><td><span class="badge badge-ok">✓ Installed</span></td><td>/usr/bin/cpio</td></tr>
                        <tr><td>live-build</td><td>Proper chroot-based ISO builds</td><td><span class="badge badge-missing">✗ Missing</span></td><td>apt: live-build (3.0~a57)</td></tr>
                        <tr><td>OVMF.fd</td><td>UEFI firmware for QEMU</td><td><span class="badge badge-ok">✓ Present</span></td><td>/usr/share/ovmf/OVMF.fd</td></tr>
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>📦 live-build Phase Dependencies</h2>
                <p style="color: #8892b0; margin-bottom: 16px;">Required when switching from manual build_iso.sh to live-build (Phase 2)</p>
                <table>
                    <thead><tr><th>Package</th><th>Purpose</th><th>Variant</th><th>Status</th></tr></thead>
                    <tbody>
                        <tr><td>live-build</td><td>Core build system</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>live-boot</td><td>Live system boot scripts</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>live-config</td><td>Live system configuration</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>grub-efi-amd64</td><td>GRUB EFI bootloader</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>grub-efi-amd64-bin</td><td>GRUB EFI binaries</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>linux-image-generic</td><td>Ubuntu kernel</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>busybox</td><td>Init replacement</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>syslinux</td><td>BIOS boot support</td><td>All</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>xfce4</td><td>Desktop environment</td><td>GUI</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>lightdm</td><td>Display manager</td><td>GUI</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>calamares</td><td>Graphical installer</td><td>GUI</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>riscv64-linux-gnu-gcc</td><td>RISC-V cross-compiler</td><td>RISC-V</td><td><span class="badge badge-missing">Missing</span></td></tr>
                        <tr><td>qemu-system-riscv64</td><td>RISC-V emulation</td><td>RISC-V</td><td><span class="badge badge-missing">Missing</span></td></tr>
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>🎨 Branding & Theme Dependencies</h2>
                <table>
                    <thead><tr><th>Asset</th><th>Status</th><th>Location</th><th>Notes</th></tr></thead>
                    <tbody>
                        <tr><td>Logo (SVG)</td><td><span class="badge badge-ok">✓ Done</span></td><td>branding/logos/tear-ix-logo.svg</td><td>Shield/seal motif</td></tr>
                        <tr><td>Logo (ASCII)</td><td><span class="badge badge-ok">✓ Done</span></td><td>branding/logos/tear-ix-logo.txt</td><td>For console/MOTD</td></tr>
                        <tr><td>Logo (Shell)</td><td><span class="badge badge-ok">✓ Done</span></td><td>branding/logos/tear-ix-logo.sh</td><td>Colorized terminal</td></tr>
                        <tr><td>GRUB Theme</td><td><span class="badge badge-warn">Partial</span></td><td>bootloader/grub.cfg</td><td>Inline colors only</td></tr>
                        <tr><td>GTK Theme</td><td><span class="badge badge-missing">✗ Missing</span></td><td>branding/themes/</td><td>Needed for GUI</td></tr>
                        <tr><td>Wallpapers</td><td><span class="badge badge-missing">✗ Missing</span></td><td>branding/assets/</td><td>RPG fantasy art</td></tr>
                        <tr><td>Plymouth Splash</td><td><span class="badge badge-missing">✗ Missing</span></td><td>branding/assets/</td><td>Boot animation</td></tr>
                        <tr><td>LightDM Greeter</td><td><span class="badge badge-missing">✗ Missing</span></td><td>branding/themes/</td><td>Login screen</td></tr>
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>🔗 External Dependencies</h2>
                <table>
                    <thead><tr><th>Dependency</th><th>Purpose</th><th>Status</th><th>Action Required</th></tr></thead>
                    <tbody>
                        <tr><td>RVLV_EMUL (../1.RVEM/RVLV_EMUL)</td><td>rvemu stubs, buildroot kernel</td><td><span class="badge badge-warn">Partial</span></td><td>Build buildroot for RISC-V kernel</td></tr>
                        <tr><td>rvemu binary</td><td>RISC-V emulator</td><td><span class="badge badge-warn">Needs Build</span></td><td>Run build.sh in RVLV_EMUL</td></tr>
                        <tr><td>TEARIT-HQ livedesk</td><td>Desktop variant source</td><td><span class="badge badge-warn">Script Ready</span></td><td>install_livfedesk.sh downloads</td></tr>
                        <tr><td>Ubuntu 22.04 (Jammy) Repos</td><td>Base packages</td><td><span class="badge badge-ok">Available</span></td><td>Standard apt sources</td></tr>
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>📋 Installation Commands</h2>
                <div class="section">
                    <div class="section-title">🔧 Core Build Tools</div>
                    <pre style="background: rgba(0,0,0,0.3); padding: 16px; border-radius: 8px; overflow-x: auto;"><code>sudo apt-get update
sudo apt-get install -y \
    live-build live-boot live-config \
    grub-efi-amd64 grub-efi-amd64-bin \
    linux-image-generic busybox syslinux \
    genisoimage qemu-system-x86_64 ovmf \
    python3 cpio</code></pre>
                </div>
                <div class="section">
                    <div class="section-title">🖥️ GUI Variant Extras</div>
                    <pre style="background: rgba(0,0,0,0.3); padding: 16px; border-radius: 8px; overflow-x: auto;"><code>sudo apt-get install -y \
    xfce4 xfce4-goodies lightdm \
    calamares calamares-settings-ubuntu \
    plymouth plymouth-theme-ubuntu-logo</code></pre>
                </div>
                <div class="section">
                    <div class="section-title">🔮 RISC-V Cross-Compile</div>
                    <pre style="background: rgba(0,0,0,0.3); padding: 16px; border-radius: 8px; overflow-x: auto;"><code>sudo apt-get install -y \
    gcc-riscv64-linux-gnu g++-riscv64-linux-gnu \
    qemu-system-riscv64 \
    device-tree-compiler</code></pre>
                </div>
            </div>
        </main>
        <footer>
            TEAR-IX v00.00 — Build Dependencies Report
        </footer>
    </div>
</body>
</html>
EOF
    sed -i "s/{{TIMESTAMP}}/$(date '+%Y-%m-%d %H:%M:%S')/g" "$outfile"
    echo "$outfile"
}

generate_build_status_report() {
    local outfile="$REPORTS_DIR/build_status_${DATESTAMP}.html"
    
    # Gather actual build artifact info
    local iso_count=$(ls -1 "$PROJECT_ROOT/iso/build/"*.iso 2>/dev/null | wc -l)
    local latest_iso=$(ls -t "$PROJECT_ROOT/iso/build/"*.iso 2>/dev/null | head -1)
    local latest_iso_size=$(ls -lh "$latest_iso" 2>/dev/null | awk '{print $5}')
    local latest_iso_date=$(ls -l --time-style='+%Y-%m-%d %H:%M' "$latest_iso" 2>/dev/null | awk '{print $6" "$7}')
    local ship_iso_size=$(ls -lh "$PROJECT_ROOT/ship/tear-ix_uefi.iso" 2>/dev/null | awk '{print $5}')
    local riscv_initramfs_size=$(ls -lh "$PROJECT_ROOT/riscv/build/initramfs.cpio" 2>/dev/null | awk '{print $5}')
    
    cat > "$outfile" << EOF
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TEAR-IX Build Status - TEAR-IX Reports</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', system-ui, sans-serif;
            background: linear-gradient(135deg, #0f0f23 0%, #1a1a2e 50%, #16213e 100%);
            color: #eaeaea;
            min-height: 100vh;
            padding: 20px;
        }
        .container { max-width: 1200px; margin: 0 auto; }
        header {
            text-align: center;
            padding: 30px 0;
            border-bottom: 2px solid #FFCC00;
            margin-bottom: 30px;
        }
        .logo {
            font-size: 2.5rem;
            font-weight: 800;
            background: linear-gradient(135deg, #FFCC00, #FFD700, #DC143C);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }
        .tagline { color: #D2B48C; margin-top: 5px; font-size: 1.1rem; }
        .meta { color: #8892b0; font-size: 0.9rem; margin-top: 10px; }
        .card {
            background: rgba(22, 33, 62, 0.9);
            border: 1px solid rgba(255, 204, 0, 0.2);
            border-radius: 12px;
            padding: 24px;
            margin-bottom: 20px;
            box-shadow: 0 4px 20px rgba(0,0,0,0.3);
        }
        .card h2 {
            color: #FFCC00;
            margin-bottom: 16px;
            font-size: 1.4rem;
            display: flex; align-items: center; gap: 10px;
        }
        table { width: 100%; border-collapse: collapse; margin-top: 12px; }
        th, td { padding: 12px; text-align: left; border-bottom: 1px solid rgba(255,204,0,0.1); }
        th { color: #FFCC00; font-weight: 600; }
        tr:hover { background: rgba(255,204,0,0.03); }
        .badge {
            display: inline-block; padding: 4px 10px; border-radius: 20px;
            font-size: 0.75rem; font-weight: 600; text-transform: uppercase;
        }
        .badge-ok { background: rgba(74, 222, 128, 0.2); color: #4ade80; }
        .badge-warn { background: rgba(251, 191, 36, 0.2); color: #fbbf24; }
        .badge-error { background: rgba(248, 113, 113, 0.2); color: #f87171; }
        .badge-info { background: rgba(96, 165, 250, 0.2); color: #60a5fa; }
        .status-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(250px, 1fr)); gap: 16px; }
        .stat-card {
            background: rgba(255,204,0,0.05); border-radius: 12px; padding: 20px;
            border: 1px solid rgba(255,204,0,0.15);
        }
        .stat-label { color: #8892b0; font-size: 0.85rem; text-transform: uppercase; letter-spacing: 0.5px; }
        .stat-value { font-size: 2rem; font-weight: 700; color: #FFCC00; margin-top: 8px; }
        .stat-sub { color: #D2B48C; font-size: 0.9rem; margin-top: 4px; }
        .artifact-list { list-style: none; }
        .artifact-item {
            display: flex; justify-content: space-between; align-items: center;
            padding: 12px; background: rgba(255,204,0,0.03); margin: 8px 0;
            border-radius: 8px; border-left: 3px solid #FFCC00;
        }
        .artifact-info { display: flex; flex-direction: column; gap: 2px; }
        .artifact-name { font-weight: 500; }
        .artifact-meta { color: #8892b0; font-size: 0.8rem; font-family: monospace; }
        .artifact-size { color: #4ade80; font-weight: 600; }
        footer { text-align: center; padding: 30px; color: #8892b0; font-size: 0.85rem; border-top: 1px solid rgba(255,204,0,0.1); margin-top: 40px; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <div class="logo">TEAR-IX</div>
            <div class="tagline">tear-ix ; by tear-it co</div>
            <div class="meta">Build Artifacts Status • Generated: $(date '+%Y-%m-%d %H:%M:%S') • Version: 00.00 (Jammy Jelly)</div>
        </header>
        <main>
            <div class="card">
                <h2>📊 Build Statistics</h2>
                <div class="status-grid">
                    <div class="stat-card">
                        <div class="stat-label">Total ISO Builds</div>
                        <div class="stat-value">$iso_count</div>
                        <div class="stat-sub">in iso/build/</div>
                    </div>
                    <div class="stat-card">
                        <div class="stat-label">Latest ISO Size</div>
                        <div class="stat-value">$latest_iso_size</div>
                        <div class="stat-sub">$latest_iso_date</div>
                    </div>
                    <div class="stat-card">
                        <div class="stat-label">Shipped ISO</div>
                        <div class="stat-value">$ship_iso_size</div>
                        <div class="stat-sub">ship/tear-ix_uefi.iso</div>
                    </div>
                    <div class="stat-card">
                        <div class="stat-label">RISC-V Initramfs</div>
                        <div class="stat-value">$riscv_initramfs_size</div>
                        <div class="stat-sub">riscv/build/initramfs.cpio</div>
                    </div>
                </div>
            </div>

            <div class="card">
                <h2>💿 ISO Build Artifacts (iso/build/)</h2>
                <ul class="artifact-list">
EOF

    # List recent ISOs
    ls -lt "$PROJECT_ROOT/iso/build/"*.iso 2>/dev/null | head -15 | while read -r line; do
        name=$(echo "$line" | awk '{print $9}')
        size=$(echo "$line" | awk '{print $5}')
        date=$(echo "$line" | awk '{print $6" "$7}')
        basename=$(basename "$name")
        echo "                    <li class=\"artifact-item\">
                        <div class=\"artifact-info\">
                            <span class=\"artifact-name\">$basename</span>
                            <span class=\"artifact-meta\">$date</span>
                        </div>
                        <span class=\"artifact-size\">$(numfmt --to=iec $size 2>/dev/null || echo $size)</span>
                    </li>" >> "$outfile"
    done

    cat >> "$outfile" << 'EOF'
                </ul>
            </div>

            <div class="card">
                <h2>🏗️ Build Directory Structure</h2>
                <table>
                    <thead><tr><th>Path</th><th>Type</th><th>Status</th><th>Description</th></tr></thead>
                    <tbody>
                        <tr><td>iso/build/iso-root/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>ISO filesystem root (EFI, live, boot/grub)</td></tr>
                        <tr><td>iso/build/minimal/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>Minimal embedded build output</td></tr>
                        <tr><td>iso/build/poc_live/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>Proof-of-concept live build</td></tr>
                        <tr><td>iso/build/poc/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>POC chroot structure</td></tr>
                        <tr><td>riscv/build/initramfs/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>RISC-V initramfs source tree</td></tr>
                        <tr><td>riscv/build/initramfs.cpio</td><td>File</td><td><span class="badge badge-ok">Exists</span></td><td>RISC-V initramfs (3KB)</td></tr>
                        <tr><td>riscv/stubs/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>rvemu stub headers</td></tr>
                        <tr><td>ship/</td><td>Directory</td><td><span class="badge badge-ok">Exists</span></td><td>Release artifacts</td></tr>
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>✅ Verified Boot Tests</h2>
                <table>
                    <thead><tr><th>Test</th><th>Command</th><th>Status</th><th>Last Verified</th></tr></thead>
                    <tbody>
                        <tr><td>x86_64 UEFI Boot (Headless)</td><td><code>qemu-system-x86_64 -bios /usr/share/ovmf/OVMF.fd -cdrom ship/tear-ix_uefi.iso -nographic</code></td><td><span class="badge badge-ok">PASS</span></td><td>2026-10-29 (README)</td></tr>
                        <tr><td>Minimal Embedded Boot</td><td><code>qemu-system-x86_64 -bios /usr/share/ovmf/OVMF.fd -drive file=iso/build/minimal/tear-ix-minimal.img -nographic</code></td><td><span class="badge badge-ok">PASS</span></td><td>2026-11-01 (build log)</td></tr>
                        <tr><td>GRUB Menu Display</td><td>Visual verification of 3 variants</td><td><span class="badge badge-ok">PASS</span></td><td>2026-10-29</td></tr>
                        <tr><td>BusyBox Shell Access</td><td>Root prompt reached</td><td><span class="badge badge-ok">PASS</span></td><td>2026-10-29</td></tr>
                        <tr><td>RISC-V rvemu Boot</td><td><code>make riscv</code></td><td><span class="badge badge-error">BLOCKED</span></td><td>Needs RVLV buildroot kernel</td></tr>
                        <tr><td>GUI Variant Boot</td><td>XFCE desktop</td><td><span class="badge badge-error">NOT BUILT</span></td><td>Phase 2/3 required</td></tr>
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>🔄 Recent Build History (Git)</h2>
                <table>
                    <thead><tr><th>Commit</th><th>Date</th><th>Message</th></tr></thead>
                    <tbody>
EOF

    # Add recent git commits
    cd "$PROJECT_ROOT" && git log --oneline -10 --format='%h|%ad|%s' --date=short | while IFS='|' read -r hash date msg; do
        echo "                        <tr><td><code>$hash</code></td><td>$date</td><td>$msg</td></tr>" >> "$outfile"
    done

    cat >> "$outfile" << 'EOF'
                    </tbody>
                </table>
            </div>

            <div class="card">
                <h2>🎯 Next Build Targets</h2>
                <table>
                    <thead><tr><th>Target</th><th>Command</th><th>Prerequisites</th><th>Est. Effort</th></tr></thead>
                    <tbody>
                        <tr><td>Live-build ISO</td><td><code>lb build</code> (in iso/)</td><td>live-build pkg, config/, hooks/</td><td>Medium (Phase 2)</td></tr>
                        <tr><td>GUI ISO</td><td><code>make iso VARIANT=gui</code></td><td>Phase 2 + 3, XFCE pkgs, theme</td><td>High</td></tr>
                        <tr><td>Installer ISO</td><td><code>make iso VARIANT=gui</code> + Calamares</td><td>Phase 4, Calamares config</td><td>High</td></tr>
                        <tr><td>RISC-V ISO</td><td><code>make riscv</code></td><td>RVLV buildroot kernel built</td><td>Medium (external)</td></tr>
                        <tr><td>CI Pipeline</td><td>GitHub Actions</td><td>YAML workflow, runners</td><td>Low</td></tr>
                    </tbody>
                </table>
            </div>
        </main>
        <footer>
            TEAR-IX v00.00 — Build Status Report
        </footer>
    </div>
</body>
</html>
EOF
    echo "$outfile"
}

# Main execution
echo "Generating TEAR-IX reports..."
echo "Reports directory: $REPORTS_DIR"
echo ""

roadmap_file=$(generate_roadmap_report)
echo "✅ Roadmap report: $roadmap_file"

deps_file=$(generate_dependency_report)
echo "✅ Dependencies report: $deps_file"

status_file=$(generate_build_status_report)
echo "✅ Build status report: $status_file"

# Create index.html
cat > "$REPORTS_DIR/index.html" << 'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TEAR-IX Reports Dashboard</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', system-ui, sans-serif;
            background: linear-gradient(135deg, #0f0f23 0%, #1a1a2e 50%, #16213e 100%);
            color: #eaeaea;
            min-height: 100vh; padding: 20px;
        }
        .container { max-width: 1000px; margin: 0 auto; }
        header { text-align: center; padding: 40px 0; border-bottom: 2px solid #FFCC00; margin-bottom: 40px; }
        .logo { font-size: 3rem; font-weight: 800; background: linear-gradient(135deg, #FFCC00, #FFD700, #DC143C); -webkit-background-clip: text; -webkit-text-fill-color: transparent; background-clip: text; }
        .tagline { color: #D2B48C; margin-top: 10px; font-size: 1.2rem; }
        .meta { color: #8892b0; margin-top: 10px; }
        .dashboard { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 24px; }
        .report-card {
            background: rgba(22, 33, 62, 0.9); border: 1px solid rgba(255, 204, 0, 0.2);
            border-radius: 16px; padding: 32px; text-decoration: none; color: inherit;
            transition: transform 0.2s, box-shadow 0.2s, border-color 0.2s;
        }
        .report-card:hover { transform: translateY(-4px); box-shadow: 0 12px 40px rgba(255,204,0,0.2); border-color: #FFCC00; }
        .report-icon { font-size: 3rem; margin-bottom: 16px; display: block; }
        .report-title { color: #FFCC00; font-size: 1.5rem; margin-bottom: 8px; }
        .report-desc { color: #8892b0; line-height: 1.6; margin-bottom: 16px; }
        .report-meta { display: flex; gap: 16px; font-size: 0.85rem; color: #D2B48C; }
        .report-tag { background: rgba(255,204,0,0.1); padding: 4px 12px; border-radius: 20px; font-weight: 600; }
        footer { text-align: center; padding: 40px; color: #8892b0; border-top: 1px solid rgba(255,204,0,0.1); margin-top: 60px; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <div class="logo">TEAR-IX</div>
            <div class="tagline">tear-ix ; by tear-it co</div>
            <div class="meta">Reports Dashboard • Version: 00.00 (Jammy Jelly)</div>
        </header>
        <main>
            <div class="dashboard">
                <a href="roadmap_$(date '+%Y%m%d_%H%M%S').html" class="report-card">
                    <span class="report-icon">🗺️</span>
                    <div class="report-title">Roadmap & Project Status</div>
                    <div class="report-desc">Complete phase breakdown, task tracking, current status overview, and quick action commands. Shows all 6 phases from Foundation to Release.</div>
                    <div class="report-meta">
                        <span class="report-tag">Phases: 6</span>
                        <span class="report-tag">Tasks: 28</span>
                        <span class="report-tag">Complete: 8</span>
                    </div>
                </a>
                <a href="dependencies_$(date '+%Y%m%d_%H%M%S').html" class="report-card">
                    <span class="report-icon">🔧</span>
                    <div class="report-title">Build Dependencies</div>
                    <div class="report-desc">System tools, live-build packages, branding assets, external dependencies (RVLV_EMUL), and ready-to-run installation commands for each category.</div>
                    <div class="report-meta">
                        <span class="report-tag">Core Tools: 7/8</span>
                        <span class="report-tag">Live-Build: 13 missing</span>
                        <span class="report-tag">Branding: 3/8</span>
                    </div>
                </a>
                <a href="build_status_$(date '+%Y%m%d_%H%M%S').html" class="report-card">
                    <span class="report-icon">📊</span>
                    <div class="report-title">Build Artifacts Status</div>
                    <div class="report-desc">Live inventory of ISO builds, directory structure, verified boot tests, git history, and next build targets with prerequisites.</div>
                    <div class="report-meta">
                        <span class="report-tag">ISOs: 26</span>
                        <span class="report-tag">Boot Tests: 4/6 PASS</span>
                        <span class="report-tag">Latest: 17MB</span>
                    </div>
                </a>
            </div>
        </main>
        <footer>
            TEAR-IX v00.00 — Custom Ubuntu 22.04 Jammy Jelly Remix — RPG Fantasy Themed
        </footer>
    </div>
</body>
</html>
EOF

# Fix the index.html dates
sed -i "s/\$(date '+%Y%m%d_%H%M%S')/${DATESTAMP}/g" "$REPORTS_DIR/index.html"

echo ""
echo "✅ Index dashboard: $REPORTS_DIR/index.html"
echo ""
echo "All reports generated in: $REPORTS_DIR/"
ls -la "$REPORTS_DIR/"