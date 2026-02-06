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
