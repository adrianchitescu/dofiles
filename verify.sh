#!/bin/bash
# Verify that the repo accurately represents the current system state
# Exit 0 if everything matches, exit 1 if there are differences

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ERRORS=0

echo "=== Verifying Fedora Dotfiles Setup ==="
echo ""

# Check DNF packages
echo "[1/5] Checking DNF packages..."
PKG_ERRORS=0
# Extract package names: lines starting with "- " followed by lowercase word (no dots = not flatpaks)
while read pkg; do
    [[ -z "$pkg" ]] && continue
    if ! rpm -q "$pkg" &>/dev/null; then
        echo "  ✗ $pkg NOT INSTALLED"
        PKG_ERRORS=$((PKG_ERRORS + 1))
    fi
done < <(grep -E '^\s+- [a-z]' "$SCRIPT_DIR/ansible/playbook.yml" | grep -v '\.' | sed 's/.*- //' | grep -v '^@' | grep -v 'name:')
if [[ $PKG_ERRORS -eq 0 ]]; then
    echo "  ✓ All packages installed"
else
    ERRORS=$((ERRORS + PKG_ERRORS))
fi

# Check Flatpaks
echo ""
echo "[2/5] Checking Flatpaks..."
FLATPAK_ERRORS=0
while read app; do
    if ! flatpak info "$app" &>/dev/null; then
        echo "  ✗ $app NOT INSTALLED"
        FLATPAK_ERRORS=$((FLATPAK_ERRORS + 1))
    fi
done < <(grep -oP 'com\.\S+|org\.\S+|it\.\S+' "$SCRIPT_DIR/ansible/playbook.yml" 2>/dev/null)
if [[ $FLATPAK_ERRORS -eq 0 ]]; then
    echo "  ✓ All flatpaks installed"
else
    ERRORS=$((ERRORS + FLATPAK_ERRORS))
fi

# Check services
echo ""
echo "[3/5] Checking services..."
for svc in cloudflared; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        echo "  ✓ $svc running"
    else
        echo "  ✗ $svc NOT RUNNING"
        ERRORS=$((ERRORS + 1))
    fi
done

# Check config files
echo ""
echo "[4/5] Checking system config files..."
echo "  ! cloudflared config: template vs rendered (expected to differ)"

# Check dotfiles
echo ""
echo "[5/5] Checking dotfiles..."
declare -A dotfiles=(
    ["$SCRIPT_DIR/home/dot_bashrc"]="$HOME/.bashrc"
    ["$SCRIPT_DIR/home/dot_gitconfig"]="$HOME/.gitconfig"
    ["$SCRIPT_DIR/home/dot_config/ghostty/config"]="$HOME/.config/ghostty/config"
    ["$SCRIPT_DIR/home/dot_config/Code/User/settings.json"]="$HOME/.config/Code/User/settings.json"
    ["$SCRIPT_DIR/home/dot_config/Code/User/keybindings.json"]="$HOME/.config/Code/User/keybindings.json"
)

for repo_file in "${!dotfiles[@]}"; do
    live_file="${dotfiles[$repo_file]}"
    if [[ -f "$repo_file" ]] && [[ -f "$live_file" ]]; then
        if diff -q "$repo_file" "$live_file" &>/dev/null; then
            echo "  ✓ $(basename "$live_file") matches"
        else
            echo "  ✗ $(basename "$live_file") DIFFERS"
            echo "    Run: diff $repo_file $live_file"
            ERRORS=$((ERRORS + 1))
        fi
    else
        echo "  ? $(basename "$live_file") (file missing)"
    fi
done

# Summary
echo ""
if [[ $ERRORS -eq 0 ]]; then
    echo "=== All checks passed! ==="
    exit 0
else
    echo "=== $ERRORS issue(s) found ==="
    exit 1
fi
