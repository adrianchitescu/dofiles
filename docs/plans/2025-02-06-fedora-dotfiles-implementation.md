# Fedora Dotfiles Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Set up a complete Ansible + Chezmoi dotfiles repo that can bootstrap a fresh Fedora installation in one command.

**Architecture:** Ansible manages system-level config (packages, services, /etc files) while Chezmoi manages user dotfiles. Bitwarden provides secrets at apply time.

**Tech Stack:** Ansible, Chezmoi, Bitwarden CLI, Bash

---

### Task 1: Create Directory Structure

**Files:**
- Create: `ansible/files/cloudflared/` (directory)
- Create: `ansible/files/opencode/` (directory)
- Create: `ansible/files/scripts/` (directory)
- Create: `home/dot_config/ghostty/` (directory)
- Create: `home/dot_config/Code/User/` (directory)
- Create: `home/dot_config/autostart/` (directory)

**Step 1: Create all directories**

```bash
mkdir -p ansible/files/cloudflared ansible/files/opencode ansible/files/scripts
mkdir -p home/dot_config/ghostty home/dot_config/Code/User home/dot_config/autostart
```

**Step 2: Verify structure**

```bash
find . -type d | grep -v .git | sort
```

Expected output includes all directories above.

**Step 3: Commit**

```bash
git add -A && git commit -m "chore: create directory structure"
```

---

### Task 2: Create Ansible Playbook

**Files:**
- Create: `ansible/playbook.yml`

**Step 1: Create the playbook**

Create `ansible/playbook.yml`:

```yaml
---
- name: Fedora System Setup
  hosts: localhost
  connection: local
  become: yes

  vars:
    # Secrets passed via -e flags from install.sh
    cloudflared_credentials: "{{ cloudflared_credentials }}"
    opencode_username: "{{ opencode_username }}"
    opencode_password: "{{ opencode_password }}"

  tasks:
    # ============ DNF REPOS ============
    - name: Add Docker CE repository
      command: dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo
      args:
        creates: /etc/yum.repos.d/docker-ce.repo

    - name: Add Flathub repository
      flatpak_remote:
        name: flathub
        flatpakrepo_url: https://flathub.org/repo/flathub.flatpakrepo
        state: present

    # ============ DNF GROUPS ============
    - name: Install Development Tools group
      dnf:
        name: "@development-tools"
        state: present

    # ============ DNF PACKAGES ============
    - name: Install curated packages
      dnf:
        name:
          # Core dev tools
          - git
          - git-lfs
          - vim-enhanced
          - tmux
          - bat
          - ripgrep
          - jq
          - helm
          - code  # VS Code

          # Containers
          - docker-ce
          - docker-ce-cli
          - containerd.io
          - docker-buildx-plugin
          - docker-compose-plugin
          - podman

          # Cloud CLIs
          - awscli2
          - azure-cli

          # Languages & runtimes
          - nodejs
          - python3
          - python3-pip

          # Terminal & System
          - ghostty
          - cloudflared

          # Config management
          - chezmoi
          - ansible
        state: present

    # ============ FLATPAKS ============
    - name: Install Flatpaks
      flatpak:
        name:
          - com.google.Chrome
          - com.discordapp.Discord
          - com.spotify.Client
          - org.signal.Signal
          - com.mongodb.Compass
          - com.github.xournalpp.xournalpp
          - it.mijorus.gearlever
          - com.mattjakeman.ExtensionManager
        state: present

    # ============ DOCKER GROUP ============
    - name: Add user to docker group
      user:
        name: "{{ ansible_user_id }}"
        groups: docker
        append: yes

    # ============ CLOUDFLARED ============
    - name: Create cloudflared config directory
      file:
        path: /etc/cloudflared
        state: directory
        mode: '0755'

    - name: Copy cloudflared config
      template:
        src: ./files/cloudflared/config.yml.j2
        dest: /etc/cloudflared/config.yml
        mode: '0644'
      notify: Restart cloudflared

    - name: Copy cloudflared credentials
      copy:
        content: "{{ cloudflared_credentials }}"
        dest: /etc/cloudflared/credentials.json
        mode: '0600'
      notify: Restart cloudflared

    - name: Enable cloudflared service
      systemd:
        name: cloudflared
        state: started
        enabled: yes

    # ============ OPENCODE ============
    - name: Create opencode credentials directory
      file:
        path: /etc/opencode
        state: directory
        mode: '0755'

    - name: Copy opencode service
      copy:
        src: ./files/opencode/opencode.service
        dest: /etc/systemd/system/opencode.service
        mode: '0644'
      notify: Reload systemd

    - name: Create opencode username file
      copy:
        content: "{{ opencode_username }}"
        dest: /etc/opencode/oc_user
        mode: '0600'

    - name: Create opencode password file
      copy:
        content: "{{ opencode_password }}"
        dest: /etc/opencode/oc_pass
        mode: '0600'

    # ============ SCRIPTS ============
    - name: Copy reset_tv script
      copy:
        src: ./files/scripts/reset_tv.sh
        dest: /home/{{ ansible_user_id }}/reset_tv.sh
        owner: "{{ ansible_user_id }}"
        group: "{{ ansible_user_id }}"
        mode: '0755'

  handlers:
    - name: Reload systemd
      systemd:
        daemon_reload: yes

    - name: Restart cloudflared
      systemd:
        name: cloudflared
        state: restarted
```

**Step 2: Verify YAML syntax**

```bash
python3 -c "import yaml; yaml.safe_load(open('ansible/playbook.yml'))" && echo "Valid YAML"
```

Expected: `Valid YAML`

**Step 3: Commit**

```bash
git add ansible/playbook.yml && git commit -m "feat: add Ansible playbook with packages, flatpaks, services"
```

---

### Task 3: Create Ansible Template Files

**Files:**
- Create: `ansible/files/cloudflared/config.yml.j2`
- Create: `ansible/files/opencode/opencode.service`
- Create: `ansible/files/scripts/reset_tv.sh`

**Step 1: Create cloudflared config template**

Create `ansible/files/cloudflared/config.yml.j2`:

```yaml
tunnel: {{ tunnel_id | default('0df34351-d30d-460b-8607-82391f26e5bf') }}
credentials-file: /etc/cloudflared/credentials.json

ingress:
  # 1. SSH Service (for VS Code)
  - hostname: ssh.chitescu.ro
    service: ssh://localhost:22

  # 2. Frontend App
  - hostname: frontend.chitescu.ro
    service: http://localhost:8081

  - hostname: open.chitescu.ro
    service: http://localhost:4096

  - hostname: mongo.chitescu.ro
    service: tcp://localhost:27017

  - hostname: mongodev.chitescu.ro
    service: tcp://localhost:27018

  # Catch-all rule (Required)
  - service: http_status:404
```

**Step 2: Create opencode service file**

Create `ansible/files/opencode/opencode.service`:

```ini
[Unit]
Description=OpenCode Server
After=network.target

[Service]
User=adidabu
Group=adidabu

LoadCredential=oc_username:/etc/opencode/oc_user

WorkingDirectory=/home/adidabu/work/medex/medicalexperts

ExecStart=/bin/sh -c '\
  P=$(cat $CREDENTIALS_DIRECTORY/oc_password); \
  OPENCODE_SERVER_PASSWORD=$P \
  exec  /usr/local/bin/opencode serve --hostname 0.0.0.0'

Restart=on-failure

[Install]
WantedBy=multi-user.target
```

**Step 3: Create reset_tv script**

Create `ansible/files/scripts/reset_tv.sh`:

```bash
#!/bin/bash
# Wait 5 seconds to ensure the NVIDIA driver and GNOME are fully ready
sleep 5

# Overwrite the config with the TV-OFF version
cp /home/$(whoami)/.config/monitors_setup_working.xml /home/$(whoami)/.config/monitors.xml

# Tell GNOME to refresh the display layout
dbus-send --session --type=method_call --dest=org.gnome.Shell /org/gnome/Mutter/DisplayConfig org.gnome.Mutter.DisplayConfig.ApplyMonitorsConfig uint32:1 uint32:1 objpath:/org/gnome/Mutter/DisplayConfig/Current
```

**Step 4: Commit**

```bash
git add ansible/files/ && git commit -m "feat: add cloudflared config, opencode service, reset_tv script"
```

---

### Task 4: Create Chezmoi Dotfiles

**Files:**
- Create: `home/dot_bashrc`
- Create: `home/dot_gitconfig`
- Create: `home/dot_config/ghostty/config`
- Create: `home/dot_config/Code/User/settings.json`
- Create: `home/dot_config/Code/User/keybindings.json`
- Create: `home/dot_config/autostart/reset-monitors.desktop`

**Step 1: Copy bashrc**

Create `home/dot_bashrc`:

```bash
# .bashrc

# Source global definitions
if [ -f /etc/bashrc ]; then
    . /etc/bashrc
fi

# User specific environment
if ! [[ "$PATH" =~ "$HOME/.local/bin:$HOME/bin:" ]]; then
    PATH="$HOME/.local/bin:$HOME/bin:$PATH"
fi
export PATH

# Uncomment the following line if you don't like systemctl's auto-paging feature:
# export SYSTEMD_PAGER=

# User specific aliases and functions
if [ -d ~/.bashrc.d ]; then
    for rc in ~/.bashrc.d/*; do
        if [ -f "$rc" ]; then
            . "$rc"
        fi
    done
fi
unset rc

# pnpm
export PNPM_HOME="/home/adidabu/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"



# opencode
export PATH=/home/adidabu/.opencode/bin:$PATH
export EDITOR="code --wait"

# opencode wrapper - auto-attach to existing server
opencode() {
    local SERVER_URL="http://localhost:4096"
    local USERNAME_FILE="/etc/opencode/oc_user"
    local PASSWORD_FILE="/etc/opencode/oc_pass"
    local WORKSPACE_ROOT="/home/adidabu/work/medex/medicalexperts"

    # Check if server is running
    if curl -s -o /dev/null -w "%{http_code}" "$SERVER_URL/global/health" 2>/dev/null | grep -qE "200|401"; then
        # If no args or --port (VSCode), attach to existing server
        if [[ "$#" -eq 0 ]] || [[ "$*" == *"--port"* ]]; then
            export OPENCODE_SERVER_USERNAME=$(tr -d '\n' < "$USERNAME_FILE" 2>/dev/null)
            export OPENCODE_SERVER_PASSWORD=$(tr -d '\n' < "$PASSWORD_FILE" 2>/dev/null)

            # If we're in a subdirectory of workspace, use --dir to set the root
            if [[ "$PWD" == "$WORKSPACE_ROOT"/* ]]; then
                command opencode attach "$SERVER_URL" --dir "$WORKSPACE_ROOT"
            else
                command opencode attach "$SERVER_URL"
            fi
            return
        fi
    fi

    # Otherwise run original command
    command opencode "$@"
}
```

**Step 2: Copy gitconfig**

Create `home/dot_gitconfig`:

```ini
[filter "lfs"]
	clean = git-lfs clean -- %f
	smudge = git-lfs smudge -- %f
	process = git-lfs filter-process
	required = true
[user]
	name = Adrian Chitescu
	email = adrian.chitescu90@gmail.com
[cola]
	theme = flat-dark-green
	icontheme = dark
	startupmode = folder
	statusindent = true
```

**Step 3: Copy ghostty config**

Create `home/dot_config/ghostty/config`:

```
# Ghostty configuration
# See https://ghostty.org/docs/config for options

theme = Catppuccin Frappe
```

**Step 4: Copy VS Code settings**

Create `home/dot_config/Code/User/settings.json`:

```json
{
    "terminal.integrated.profiles.linux": {
        "bash": {
            "path": "bash",
            "args": ["-l"]
        }
    },
    "terminal.integrated.defaultProfile.linux": "bash",
    "files.watcherExclude": {
        "**/.git/objects/**": true,
        "**/.git/subtree-cache/**": true,
        "**/node_modules/*/**": true,
        "**/.hg/store/**": true
    },
    "git.autorefresh": false,
    "github.copilot.enable": {
        "javascript": true,
        "vue": true,
        "json": true,
        "shellscript": true,
        "plaintext": false,
        "markdown": false,
        "scminput": false
    },
    "search.searchOnType": true,
    "search.followSymlinks": false,
    "search.collapseResults": "auto",
    "search.maxResults": 2000,
    "continue.enableTabAutocomplete": true,
    "vue.server.hybridMode": false,
    "typescript.disableAutomaticTypeAcquisition": true,
    "agent.agent.enable": true,
    "diffEditor.ignoreTrimWhitespace": false,
    "claudeCode.useTerminal": true,
    "claudeCode.preferredLocation": "panel",
    "update.showReleaseNotes": false
}
```

**Step 5: Copy VS Code keybindings**

Create `home/dot_config/Code/User/keybindings.json`:

```json
[
    {
        "key": "shift+enter",
        "command": "workbench.action.terminal.sendSequence",
        "args": {
            "text": "\\\r\n"
        },
        "when": "terminalFocus"
    }
]
```

**Step 6: Copy autostart desktop file**

Create `home/dot_config/autostart/reset-monitors.desktop`:

```ini
[Desktop Entry]
Type=Application
Name=Fix Monitor Setup
Exec=/home/adidabu/reset_tv.sh
X-GNOME-Autostart-enabled=true
Icon=display-symbolic
Terminal=false
Comment=Disables the TV on login
```

**Step 7: Commit**

```bash
git add home/ && git commit -m "feat: add Chezmoi dotfiles (bashrc, gitconfig, ghostty, vscode, autostart)"
```

---

### Task 5: Create VS Code Extensions Install Script

**Files:**
- Create: `home/run_once_install-vscode-extensions.sh`

**Step 1: Create the script**

Create `home/run_once_install-vscode-extensions.sh`:

```bash
#!/bin/bash
# Install VS Code extensions (runs once on chezmoi apply)

extensions=(
    "anthropic.claude-code"
    "dbaeumer.vscode-eslint"
    "docker.docker"
    "donjayamanne.githistory"
    "esbenp.prettier-vscode"
    "ms-azuretools.vscode-containers"
    "ms-azuretools.vscode-docker"
    "ms-playwright.playwright"
    "ms-vscode-remote.remote-containers"
    "redis.redis-for-vscode"
    "sst-dev.opencode"
    "vue.volar"
)

for ext in "${extensions[@]}"; do
    code --install-extension "$ext" --force 2>/dev/null || true
done

echo "VS Code extensions installed."
```

**Step 2: Commit**

```bash
git add home/run_once_install-vscode-extensions.sh && git commit -m "feat: add VS Code extensions installer script"
```

---

### Task 6: Create Chezmoi Configuration

**Files:**
- Create: `.chezmoi.yaml.tmpl`

**Step 1: Create chezmoi config**

Create `.chezmoi.yaml.tmpl`:

```yaml
sourceDir: {{ .chezmoi.sourceDir }}/home

data:
  name: "Adrian Chitescu"
  email: "adrian.chitescu90@gmail.com"
```

**Step 2: Commit**

```bash
git add .chezmoi.yaml.tmpl && git commit -m "feat: add Chezmoi configuration"
```

---

### Task 7: Create Bootstrap Script

**Files:**
- Create: `install.sh`

**Step 1: Create install.sh**

Create `install.sh`:

```bash
#!/bin/bash
set -e

echo "=== Fedora Dotfiles Bootstrap ==="
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if running as root
if [[ $EUID -eq 0 ]]; then
    echo -e "${RED}Do not run this script as root. Run as your normal user.${NC}"
    exit 1
fi

# 1. Install minimal dependencies
echo -e "${YELLOW}[1/5] Installing Ansible and Bitwarden CLI...${NC}"
sudo dnf install -y ansible git

# Install Bitwarden CLI via npm (more reliable than snap on Fedora)
if ! command -v bw &> /dev/null; then
    sudo dnf install -y nodejs npm
    sudo npm install -g @bitwarden/cli
fi

# 2. Login to Bitwarden
echo -e "${YELLOW}[2/5] Logging into Bitwarden...${NC}"
echo "Enter your Bitwarden master password when prompted."

if bw status | grep -q '"status":"unlocked"'; then
    echo "Bitwarden already unlocked."
    export BW_SESSION=$(bw unlock --raw)
elif bw status | grep -q '"status":"locked"'; then
    export BW_SESSION=$(bw unlock --raw)
else
    export BW_SESSION=$(bw login --raw)
fi

# 3. Fetch secrets from Bitwarden
echo -e "${YELLOW}[3/5] Fetching secrets from Bitwarden...${NC}"

CLOUDFLARED_CREDS=$(bw get item "cloudflared-tunnel" --session "$BW_SESSION" | jq -r '.notes // empty')
if [[ -z "$CLOUDFLARED_CREDS" ]]; then
    CLOUDFLARED_CREDS=$(bw get item "cloudflared-tunnel" --session "$BW_SESSION" | jq -r '.fields[] | select(.name=="credentials_json") | .value')
fi

OPENCODE_USER=$(bw get item "opencode-server" --session "$BW_SESSION" | jq -r '.login.username // empty')
if [[ -z "$OPENCODE_USER" ]]; then
    OPENCODE_USER=$(bw get item "opencode-server" --session "$BW_SESSION" | jq -r '.fields[] | select(.name=="username") | .value')
fi

OPENCODE_PASS=$(bw get item "opencode-server" --session "$BW_SESSION" | jq -r '.login.password // empty')
if [[ -z "$OPENCODE_PASS" ]]; then
    OPENCODE_PASS=$(bw get item "opencode-server" --session "$BW_SESSION" | jq -r '.fields[] | select(.name=="password") | .value')
fi

# Verify secrets were fetched
if [[ -z "$CLOUDFLARED_CREDS" ]] || [[ -z "$OPENCODE_USER" ]] || [[ -z "$OPENCODE_PASS" ]]; then
    echo -e "${RED}Failed to fetch all secrets from Bitwarden.${NC}"
    echo "Make sure you have items named 'cloudflared-tunnel' and 'opencode-server' in Bitwarden."
    exit 1
fi

echo -e "${GREEN}Secrets fetched successfully.${NC}"

# 4. Run Ansible playbook
echo -e "${YELLOW}[4/5] Running Ansible playbook (will ask for sudo password)...${NC}"
ansible-playbook ./ansible/playbook.yml \
    --ask-become-pass \
    -e "cloudflared_credentials='$CLOUDFLARED_CREDS'" \
    -e "opencode_username='$OPENCODE_USER'" \
    -e "opencode_password='$OPENCODE_PASS'"

# 5. Initialize Chezmoi
echo -e "${YELLOW}[5/5] Applying Chezmoi dotfiles...${NC}"
chezmoi init --apply --source="$(pwd)"

echo ""
echo -e "${GREEN}=== Bootstrap Complete! ===${NC}"
echo ""
echo "Next steps:"
echo "  1. Restart your shell: exec bash"
echo "  2. Verify installation: ./verify.sh"
echo "  3. Log out and back in for docker group to take effect"
```

**Step 2: Make executable**

```bash
chmod +x install.sh
```

**Step 3: Commit**

```bash
git add install.sh && git commit -m "feat: add bootstrap install script"
```

---

### Task 8: Create Update Script

**Files:**
- Create: `update.sh`

**Step 1: Create update.sh**

Create `update.sh`:

```bash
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
```

**Step 2: Make executable**

```bash
chmod +x update.sh
```

**Step 3: Commit**

```bash
git add update.sh && git commit -m "feat: add update script to check system state"
```

---

### Task 9: Create Verify Script

**Files:**
- Create: `verify.sh`

**Step 1: Create verify.sh**

Create `verify.sh`:

```bash
#!/bin/bash
# Verify that the repo accurately represents the current system state
# Exit 0 if everything matches, exit 1 if there are differences

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ERRORS=0

echo "=== Verifying Fedora Dotfiles Setup ==="
echo ""

# Check DNF packages
echo "[1/5] Checking DNF packages..."
grep -oP '^\s+- \K[\w-]+' "$SCRIPT_DIR/ansible/playbook.yml" 2>/dev/null | while read pkg; do
    if ! rpm -q "$pkg" &>/dev/null; then
        echo "  ✗ $pkg NOT INSTALLED"
        ERRORS=$((ERRORS + 1))
    fi
done
if [[ $ERRORS -eq 0 ]]; then
    echo "  ✓ All packages installed"
fi

# Check Flatpaks
echo ""
echo "[2/5] Checking Flatpaks..."
FLATPAK_ERRORS=0
grep -oP 'com\.\S+|org\.\S+|it\.\S+' "$SCRIPT_DIR/ansible/playbook.yml" 2>/dev/null | while read app; do
    if ! flatpak info "$app" &>/dev/null; then
        echo "  ✗ $app NOT INSTALLED"
        FLATPAK_ERRORS=$((FLATPAK_ERRORS + 1))
    fi
done
if [[ $FLATPAK_ERRORS -eq 0 ]]; then
    echo "  ✓ All flatpaks installed"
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
if diff -q "$SCRIPT_DIR/ansible/files/cloudflared/config.yml.j2" /etc/cloudflared/config.yml &>/dev/null; then
    echo "  ✓ cloudflared config matches (template vs live - may differ in variables)"
else
    echo "  ! cloudflared config differs (expected - template vs rendered)"
fi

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
        echo "  ? $(basename "$live_file") (file not found)"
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
```

**Step 2: Make executable**

```bash
chmod +x verify.sh
```

**Step 3: Commit**

```bash
git add verify.sh && git commit -m "feat: add verify script to validate installation"
```

---

### Task 10: Run Verification

**Step 1: Run verify.sh against live system**

```bash
./verify.sh
```

Expected: Most checks should pass. Some minor differences are OK (like the cloudflared template vs rendered file).

**Step 2: Fix any differences**

If dotfiles don't match, update the repo files to match the live system:

```bash
# Example: if bashrc differs
cp ~/.bashrc home/dot_bashrc
git add home/dot_bashrc && git commit -m "fix: sync bashrc with live system"
```

**Step 3: Final commit with all files**

```bash
git status
# If any uncommitted changes, commit them
```

---

### Task 11: Update README

**Files:**
- Modify: `README.md`

**Step 1: Update README**

Replace `README.md` content with:

```markdown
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
- Flatpaks: Chrome, Discord, Spotify, Signal, MongoDB Compass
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

## Secrets

Stored in Bitwarden (folder: "fedora stuff"):
- `cloudflared-tunnel`: Cloudflare tunnel credentials
- `opencode-server`: OpenCode service credentials
```

**Step 2: Commit**

```bash
git add README.md && git commit -m "docs: update README with usage instructions"
```

---

### Task 12: Push and Test

**Step 1: Push branch**

```bash
git push -u origin emdash/fedoraconfig-claude-4yz
```

**Step 2: Create PR or merge to main**

After verification passes, merge to main for use on fresh installs.
