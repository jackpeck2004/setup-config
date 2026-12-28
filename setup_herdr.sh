#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"

# Install Herdr if missing: Homebrew on macOS, the official installer on
# Linux (places the release binary in ~/.local/bin).
if ! command -v herdr &>/dev/null; then
    if [ "$(uname -s)" = Darwin ] && command -v brew &>/dev/null; then
        brew install herdr
    else
        curl -fsSL https://herdr.dev/install.sh | sh
    fi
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
# repo updates the local Herdr config on every machine with no re-run.
# Machine-local files (logs, sockets, session state, plugins) are not linked.
# Anything that writes config.toml writes through the symlink into this
# repo — review such changes before committing.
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

link config.toml "$REPO_DIR/herdr/config.toml"

# Mistral Vibe plugin: reports Vibe session state to Herdr panes. Tracks the
# latest default branch; update an existing install with `herdr plugin update`.
# Registration works without a running Herdr server.
PLUGIN_ID="herdr-mistral-vibe"
if grep -q "$PLUGIN_ID" "$CONFIG_DIR/plugins.json" 2>/dev/null; then
    echo "herdr plugin $PLUGIN_ID already installed, skipping"
else
    herdr plugin install meuble/Herdr-mistral-vibe --yes
fi

# Install the plugin's Vibe hooks into ~/.vibe/hooks.toml. The installer is
# idempotent (managed block, existing hooks preserved) and needs python3.
if output="$(herdr plugin action invoke "$PLUGIN_ID.install" 2>&1)"; then
    echo "$output"
else
    echo "$output" >&2
    echo "warning: could not install the Mistral Vibe hooks." >&2
    echo "Start Herdr once (run 'herdr'), then re-run this script or run:" >&2
    echo "  herdr plugin action invoke $PLUGIN_ID.install" >&2
fi

echo "Herdr config linked from $REPO_DIR/herdr into $CONFIG_DIR"
