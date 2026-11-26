#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"

if ! command -v jq &>/dev/null; then
    echo "Install jq before running setup_opencode.sh." >&2
    exit 1
fi

# Keep existing V2 installations, including the official installer's binary
# before a new shell has picked up its PATH change.
if [[ "$(opencode --version 2>/dev/null || true)" != "opencode v2."* &&
      "$("$HOME/.opencode/bin/opencode" --version 2>/dev/null || true)" != "opencode v2."* ]]; then
    curl -fsSL https://opencode.ai/v2/install | bash
fi

umask 077
mkdir -p "$CONFIG_DIR"
scratch="$(mktemp -d "$CONFIG_DIR/.setup.XXXXXX")"
trap 'rm -f "$scratch/opencode.json" "$scratch/cli.json"; rmdir "$scratch"' EXIT

if [ "$(uname -s)" = Darwin ]; then
    jq -s '.[0] * .[1]' "$REPO_DIR/opencode/opencode.json" "$REPO_DIR/opencode/macos.json" > "$scratch/opencode.json"
else
    cp "$REPO_DIR/opencode/opencode.json" "$scratch/opencode.json"
fi

# CLI settings are user-writable. Keep unrelated preferences and plugin entries
# (including those added by Herdr) while applying the repo's preferences.
if [ -f "$CONFIG_DIR/cli.json" ]; then
    jq -es 'select(length == 2 and (.[0] | type == "object")) | .[0] * .[1]' \
        "$CONFIG_DIR/cli.json" "$REPO_DIR/opencode/cli.json" > "$scratch/cli.json"
else
    cp "$REPO_DIR/opencode/cli.json" "$scratch/cli.json"
fi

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

# Both extensions are loaded by OpenCode; keep the installer-managed file only.
backup "$CONFIG_DIR/opencode.jsonc"
for file in opencode.json cli.json; do
    if [ ! -L "$CONFIG_DIR/$file" ] && cmp -s "$scratch/$file" "$CONFIG_DIR/$file"; then
        continue
    fi
    backup "$CONFIG_DIR/$file"
    mv "$scratch/$file" "$CONFIG_DIR/$file"
done

echo "OpenCode config installed in $CONFIG_DIR"
