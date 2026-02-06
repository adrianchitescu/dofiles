#!/bin/bash
# Helper script to see what's installed on the system vs what's tracked

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_packages() {
    echo "=== DNF Packages ==="
    echo "Packages in playbook that are installed:"
    grep -oP '^\s+- \K[\w-]+' "$SCRIPT_DIR/ansible/playbook.yml" 2>/dev/null | while read pkg; do
        if rpm -q "$pkg" &>/dev/null; then
            echo "  ✓ $pkg"
        else
            echo "  ✗ $pkg (not installed)"
        fi
    done
    echo ""
    echo "Tip: To add a new package, edit ansible/playbook.yml"
}

show_flatpaks() {
    echo "=== Installed Flatpaks ==="
    flatpak list --app --columns=application 2>/dev/null | while read app; do
        if grep -q "$app" "$SCRIPT_DIR/ansible/playbook.yml" 2>/dev/null; then
            echo "  ✓ $app (tracked)"
        else
            echo "  ? $app (not tracked)"
        fi
    done
    echo ""
    echo "Tip: To track a flatpak, add it to ansible/playbook.yml"
}

show_services() {
    echo "=== System Services ==="
    for svc in cloudflared opencode docker; do
        if systemctl is-active --quiet "$svc" 2>/dev/null; then
            echo "  ✓ $svc (running)"
        elif systemctl is-enabled --quiet "$svc" 2>/dev/null; then
            echo "  ○ $svc (enabled, not running)"
        else
            echo "  ✗ $svc (not enabled)"
        fi
    done
}

show_dotfiles() {
    echo "=== Dotfiles (Chezmoi) ==="
    chezmoi diff --no-pager 2>/dev/null
    if [[ $? -eq 0 ]]; then
        echo "  ✓ All dotfiles in sync"
    fi
    echo ""
    echo "Tip: To update a dotfile, run: chezmoi re-add ~/.bashrc"
}

case "${1:-all}" in
    packages)
        show_packages
        ;;
    flatpaks)
        show_flatpaks
        ;;
    services)
        show_services
        ;;
    dotfiles)
        show_dotfiles
        ;;
    all)
        show_packages
        echo ""
        show_flatpaks
        echo ""
        show_services
        echo ""
        show_dotfiles
        ;;
    *)
        echo "Usage: $0 {packages|flatpaks|services|dotfiles|all}"
        exit 1
        ;;
esac
