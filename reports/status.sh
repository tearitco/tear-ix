#!/usr/bin/env bash
# TEAR-IX Quick Status Check
# Shows current build status, recent reports, and next actions

set -euo pipefail

PROJECT_ROOT="/home/jb/Desktop/ele-desk+cal/TEAR-IX"
REPORTS_DIR="$PROJECT_ROOT/reports"

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  🛡️  TEAR-IX STATUS  tear-ix ; by tear-it co  🛡️           ║"
echo "║  Version 00.00 - Jammy Jellyfish                           ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Git status
echo "📦 Git Status:"
cd "$PROJECT_ROOT"
git_status=$(git status --short)
if [ -z "$git_status" ]; then
    echo "   ✅ Working tree clean"
else
    echo "   ⚠️  Uncommitted changes:"
    echo "$git_status" | sed 's/^/      /'
fi
echo "   Branch: $(git branch --show-current)"
echo "   Last commit: $(git log -1 --format='%h %s (%cr)')"
echo ""

# Build artifacts
echo "💿 Build Artifacts:"
iso_count=$(ls -1 "$PROJECT_ROOT/iso/build/"*.iso 2>/dev/null | wc -l)
latest_iso=$(ls -t "$PROJECT_ROOT/iso/build/"*.iso 2>/dev/null | head -1)
if [ -n "$latest_iso" ]; then
    size=$(ls -lh "$latest_iso" | awk '{print $5}')
    echo "   ISOs in iso/build/: $iso_count"
    echo "   Latest: $(basename "$latest_iso") ($size)"
else
    echo "   No ISOs found"
fi

if [ -f "$PROJECT_ROOT/ship/tear-ix_uefi.iso" ]; then
    ship_size=$(ls -lh "$PROJECT_ROOT/ship/tear-ix_uefi.iso" | awk '{print $5}')
    echo "   Shipped: tear-ix_uefi.iso ($ship_size)"
fi

if [ -f "$PROJECT_ROOT/riscv/build/initramfs.cpio" ]; then
    rv_size=$(ls -lh "$PROJECT_ROOT/riscv/build/initramfs.cpio" | awk '{print $5}')
    echo "   RISC-V initramfs: $rv_size"
fi
echo ""

# Reports
echo "📊 Reports (in $REPORTS_DIR/):"
latest_roadmap=$(ls -t "$REPORTS_DIR"/roadmap_*.html 2>/dev/null | head -1)
latest_deps=$(ls -t "$REPORTS_DIR"/dependencies_*.html 2>/dev/null | head -1)
latest_status=$(ls -t "$REPORTS_DIR"/build_status_*.html 2>/dev/null | head -1)

for report in "$latest_roadmap" "$latest_deps" "$latest_status"; do
    if [ -n "$report" ] && [ -f "$report" ]; then
        mtime=$(stat -c '%y' "$report" | cut -d'.' -f1)
        echo "   ✅ $(basename "$report") - $mtime"
    fi
done

if [ -f "$REPORTS_DIR/index.html" ]; then
    echo "   📄 Dashboard: index.html"
fi
echo ""

# Dependencies check
echo "🔧 Key Dependencies:"
for tool in grub-mkimage genisoimage qemu-system-x86_64 python3 cpio live-build; do
    if command -v "$tool" >/dev/null 2>&1; then
        echo "   ✅ $tool"
    else
        echo "   ❌ $tool (missing)"
    fi
done

if [ -f /usr/share/ovmf/OVMF.fd ]; then
    echo "   ✅ OVMF.fd"
else
    echo "   ❌ OVMF.fd (missing)"
fi
echo ""

# Next actions
echo "⚡ Quick Commands:"
echo "   make iso              # Build headless ISO"
echo "   make minimal          # Build ~15MB embedded"
echo "   make minimal-test     # Test minimal in QEMU"
echo "   make test             # Run validation tests"
echo "   make clean            # Clean build artifacts"
echo "   ./reports/generate_reports.sh  # Regenerate reports"
echo "   ./reports/monitor.sh   # Start build monitor (background)"
echo ""

# Recent reports content summary
if [ -n "$latest_roadmap" ] && [ -f "$latest_roadmap" ]; then
    echo "📋 Roadmap Summary (from latest report):"
    grep -oP '(?<=<span class="badge badge-)[^"]*(?=">)' "$latest_roadmap" 2>/dev/null | sort | uniq -c | while read count badge; do
        case $badge in
            done) echo "   ✅ Done: $count tasks" ;;
            wip) echo "   🔄 In Progress: $count tasks" ;;
            todo) echo "   📝 Todo: $count tasks" ;;
            blocked) echo "   🚫 Blocked: $count tasks" ;;
        esac
    done
fi

echo ""
echo "═══════════════════════════════════════════════════════════════"