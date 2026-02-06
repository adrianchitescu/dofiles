# Fedora Dotfiles - Ansible + Chezmoi Design

## Overview

A dotfiles repository using the "Pro-Hybrid" approach: Ansible for system-level setup (packages, services, /etc configs) and Chezmoi for user-level dotfiles. Secrets managed via Bitwarden.

## Goals

- One-click fresh Fedora installation via `install.sh`
- Reproducible system: packages, flatpaks, services, configs
- Secrets never stored in repo (fetched from Bitwarden at apply time)
- Easy to update: `chezmoi re-add` for dotfiles, `update.sh` for packages
- Verifiable: `verify.sh` confirms repo matches live system

## Project Structure

```
~/work/dofiles/
├── ansible/
│   ├── playbook.yml              # System-level setup (sudo required)
│   └── files/
│       ├── cloudflared/
│       │   └── config.yml.j2     # Tunnel config (secrets templated)
│       ├── opencode/
│       │   └── opencode.service  # Systemd unit file
│       └── scripts/
│           └── reset_tv.sh       # Monitor reset script
├── home/                         # Chezmoi source (maps to ~/)
│   ├── dot_bashrc
│   ├── dot_gitconfig
│   ├── dot_config/
│   │   ├── ghostty/
│   │   │   └── config
│   │   ├── Code/
│   │   │   └── User/
│   │   │       ├── settings.json
│   │   │       └── keybindings.json
│   │   └── autostart/
│   │       └── reset-monitors.desktop
│   └── run_onchange_after_ansible.sh.tmpl
├── .chezmoi.yaml.tmpl            # Chezmoi config
├── install.sh                    # Bootstrap for fresh Fedora
├── update.sh                     # Rescan system for new tools
└── verify.sh                     # Validate repo matches system
```

## Components

### 1. Ansible Playbook

Manages system-level configuration requiring sudo.

**DNF Groups:**
- `@development-tools`

**DNF Packages (curated):**
- Dev: git, git-lfs, vim-enhanced, tmux, bat, ripgrep, jq, helm
- Containers: docker-ce, docker-compose-plugin, podman
- Cloud: awscli2, azure-cli
- Languages: nodejs, python3, python3-pip
- System: ghostty, cloudflared, chezmoi, bitwarden-cli (bw)

**Flatpaks:**
- com.google.Chrome
- com.discordapp.Discord
- com.spotify.Client
- org.signal.Signal
- com.mongodb.Compass
- com.github.xournalpp.xournalpp
- it.mijorus.gearlever
- com.mattjakeman.ExtensionManager

**System Services:**
- cloudflared (tunnel to ssh.chitescu.ro, frontend, opencode, mongo)
- opencode (OpenCode server with credentials)

### 2. Chezmoi Dotfiles

User-level configuration files.

**Tracked files:**
- `~/.bashrc` - pnpm, bun, opencode wrapper function
- `~/.gitconfig` - LFS, user identity, git-cola theme
- `~/.config/ghostty/config` - Catppuccin Frappe theme
- `~/.config/Code/User/settings.json` - VS Code settings
- `~/.config/Code/User/keybindings.json` - VS Code keybindings
- `~/.config/autostart/reset-monitors.desktop` - TV disable on login

**VS Code Extensions (installed via script):**
- anthropic.claude-code
- dbaeumer.vscode-eslint
- docker.docker
- esbenp.prettier-vscode
- ms-azuretools.vscode-docker
- ms-vscode-remote.remote-containers
- vue.volar
- sst-dev.opencode
- (and others)

### 3. Secrets Management (Bitwarden)

Secrets stored in Bitwarden folder "fedora stuff":

| Item Name | Fields | Purpose |
|-----------|--------|---------|
| cloudflared-tunnel | tunnel_id, credentials_json | Cloudflare tunnel auth |
| opencode-server | username, password | OpenCode service auth |

Chezmoi fetches secrets via `bw` CLI at apply time. Never stored in repo.

### 4. Scripts

**install.sh** - Fresh Fedora bootstrap:
1. Install ansible, git, bw
2. Login to Bitwarden
3. Run Ansible playbook (with secrets from Bitwarden)
4. Initialize Chezmoi

**update.sh** - Rescan system:
- `./update.sh packages` - Show installed packages not in playbook
- `./update.sh flatpaks` - List installed flatpaks
- `./update.sh services` - Show enabled services
- `./update.sh all` - All of the above

**verify.sh** - Validate installation:
- Check all playbook packages are installed
- Check all flatpaks are installed
- Check services are running
- Diff dotfiles against live system
- Exit 0 if everything matches

**run_onchange_after_ansible.sh.tmpl** - Chezmoi hook:
- Triggered when playbook.yml changes
- Fetches secrets from Bitwarden
- Runs Ansible automatically

## Workflows

### Fresh Install
```bash
git clone git@github.com:adrianchitescu/dofiles.git
cd dofiles
./install.sh
# Enter Bitwarden credentials
# Enter sudo password
# Done - restart shell
```

### Update a Dotfile
```bash
# Edit the file directly
vim ~/.bashrc

# Add changes to repo
chezmoi re-add ~/.bashrc

# Commit and push
cd ~/work/dofiles && git add -A && git commit -m "update bashrc" && git push
```

### Add New Package
```bash
# Edit playbook
vim ~/work/dofiles/ansible/playbook.yml
# Add package to DNF list

# Apply (Chezmoi will trigger Ansible)
chezmoi apply
```

### Verify Setup
```bash
./verify.sh
# All checks should pass on a correctly configured system
```

## Implementation Tasks

1. Create `ansible/playbook.yml` with packages, flatpaks, services
2. Create `ansible/files/` with cloudflared config, opencode service, scripts
3. Copy dotfiles to `home/` directory with Chezmoi naming
4. Create `.chezmoi.yaml.tmpl` configuration
5. Create `run_onchange_after_ansible.sh.tmpl` hook
6. Create `install.sh` bootstrap script
7. Create `update.sh` helper script
8. Create `verify.sh` validation script
9. Test with `verify.sh` against live system
10. Test dry-run modes (ansible --check, chezmoi --dry-run)
