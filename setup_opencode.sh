#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"

# Keep existing V2 installations, including the official installer's binary
# before a new shell has picked up its PATH change.
if [[ "$(opencode --version 2>/dev/null || true)" != "opencode v2."* &&
      "$("$HOME/.opencode/bin/opencode" --version 2>/dev/null || true)" != "opencode v2."* ]]; then
    curl -fsSL https://opencode.ai/v2/install | bash
fi

umask 077
mkdir -p "$CONFIG_DIR"

backup_dir=""
backup() {
    local path="$1"
    if [ -e "$path" ] || [ -L "$path" ]; then
        if [ -z "$backup_dir" ]; then
            backup_dir="$(mktemp -d "$CONFIG_DIR/.backup.XXXXXX")"
        fi
        mv "$path" "$backup_dir/"
        echo "Backed up $path to $backup_dir/"
    fi
}

# Symlink $1 (a name inside CONFIG_DIR) to the repo file $2, so pulling this
# repo updates the local OpenCode config on every machine with no re-run.
# Anything already at the target is backed up first. Machine-local files
# (service.json, tui.jsonc, Herdr's plugins, the omlx-api-key file) are
# deliberately not linked.
link() {
    local name="$1" source="$2"
    local target="$CONFIG_DIR/$name"
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$source" ]; then
        echo "$name already linked, skipping"
        return
    fi
    backup "$target"
    ln -s "$source" "$target"
    echo "Linked $target -> $source"
}

link opencode.json "$REPO_DIR/opencode/opencode.json"
link cli.json "$REPO_DIR/opencode/cli.json"
link AGENTS.md "$REPO_DIR/opencode/AGENTS.md"

# OpenCode discovers TUI plugins in this directory alongside local integrations.
mkdir -p "$CONFIG_DIR/plugins"
link plugins/agents-sidebar "$REPO_DIR/opencode/agents-sidebar"

# Patched copy of the Mistral Vibe plugin, loaded as "./mistral-vibe" (OpenCode
# resolves that against CONFIG_DIR). Its one dependency is not in the repo.
link mistral-vibe "$REPO_DIR/opencode/mistral-vibe"
if command -v npm &>/dev/null; then
    (cd "$REPO_DIR/opencode/mistral-vibe" && npm ci --ignore-scripts --no-audit --no-fund)
else
    echo "npm not found: install Node.js and re-run to enable the Mistral Vibe plugin." >&2
fi

if [ "$(uname -s)" = Darwin ]; then
    # OpenCode loads both opencode.json and opencode.jsonc and merges them
    # (jsonc wins on conflicts), so the macOS overlay is linked as jsonc
    # instead of being merged into opencode.json.
    link opencode.jsonc "$REPO_DIR/opencode/macos.json"
else
    # Both extensions are loaded by OpenCode; keep the installer-managed
    # file only.
    backup "$CONFIG_DIR/opencode.jsonc"
fi

echo "OpenCode config linked from $REPO_DIR/opencode into $CONFIG_DIR"
