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
