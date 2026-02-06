# Fedora Dotfiles

Ansible + Chezmoi setup for reproducible Fedora installations.

## Quick Start (Fresh Fedora)

```bash
git clone git@github.com:adrianchitescu/dofiles.git
cd dofiles
./install.sh
```

## What's Included

**System (Ansible):**
- DNF packages: git, docker, nodejs, bat, ripgrep, ghostty, etc.
- Flatpaks: Chrome, Discord, Spotify, Signal, MongoDB Compass, GearLever, Extension Manager
- Services: cloudflared tunnel, opencode server

**User (Chezmoi):**
- Shell: bashrc with pnpm, bun, opencode wrapper
- Git: LFS, user config, git-cola theme
- Terminal: Ghostty with Catppuccin Frappe
- VS Code: settings, keybindings, extensions

## Commands

```bash
./install.sh     # Bootstrap fresh Fedora
./update.sh      # Check what's installed vs tracked
./verify.sh      # Validate repo matches system
```

## Updating Configs

```bash
# After changing a dotfile
chezmoi re-add ~/.bashrc
git add -A && git commit -m "update bashrc" && git push

# After installing a new package
# Edit ansible/playbook.yml, then:
chezmoi apply
```

## Secrets

Stored in Bitwarden (folder: "fedora stuff"):
- `cloudflared-tunnel`: Cloudflare tunnel credentials
- `opencode-server`: OpenCode service credentials
