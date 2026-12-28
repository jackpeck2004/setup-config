#!/usr/bin/env bash

# Tool installers in this repo (fnm, uv, pnpm) wire themselves into
# ~/.zshrc, not this script's own shell. Re-derive PATH the way a real
# interactive zsh session would, so the checks below reflect what a user
# actually gets in their terminal instead of whatever this script inherited.
if [ -z "$CHECK_SH_REEXEC" ] && [ -f "$HOME/.zshrc" ] && command -v zsh &>/dev/null; then
    export CHECK_SH_REEXEC=1
    exec zsh -c 'source "$HOME/.zshrc" &>/dev/null; export PATH; exec bash "$0" "$@"' "$0" "$@"
fi

OS="$(uname -s)"
FAIL=0

pass() { echo "  OK   $1"; }
fail() { echo "  FAIL $1"; FAIL=1; }

check_cmd() {
    if command -v "$1" &>/dev/null; then
        pass "$1 ($(command -v "$1"))"
    else
        fail "$1 not found on PATH"
    fi
}

echo "== shell config =="

SHELL_RC="$HOME/.zshrc"

if [ -f "$SHELL_RC" ] && grep -Fq "source ~/.config/alias" "$SHELL_RC"; then
    pass "$SHELL_RC sources ~/.config/alias"
else
    fail "$SHELL_RC does not source ~/.config/alias"
fi

if [ -f "$HOME/.config/alias" ]; then
    pass "~/.config/alias present"
else
    fail "~/.config/alias missing"
fi

if [ -d "$HOME/.oh-my-zsh" ]; then
    pass "oh-my-zsh installed"
else
    fail "oh-my-zsh not installed"
fi

if grep -Fq 'ZSH_THEME="gentoo"' "$SHELL_RC" 2>/dev/null; then
    pass "ZSH_THEME set to gentoo"
else
    fail "ZSH_THEME not set to gentoo in $SHELL_RC"
fi

echo "== core tools =="
for c in git curl wget cmake tmux tig rg fd go; do
    check_cmd "$c"
done

echo "== language toolchains =="
check_cmd uv
check_cmd fnm
check_cmd node
check_cmd pnpm
check_cmd nvim

if command -v node &>/dev/null; then
    if node -e "process.exit(0)" &>/dev/null; then
        pass "node runs"
    else
        fail "node installed but failed to execute"
    fi
fi

if command -v uv &>/dev/null; then
    if uv python find &>/dev/null; then
        pass "uv has a default python"
    else
        fail "uv installed but no default python found"
    fi
fi

echo "== dev environment =="

if [ -d "$HOME/.config/nvim" ]; then
    pass "nvim config present"
else
    fail "nvim config (~/.config/nvim) missing"
fi

if git config --global --get alias.clone-for-worktrees &>/dev/null; then
    pass "git clone-for-worktrees alias configured"
else
    fail "git clone-for-worktrees alias missing"
fi

if [ -f "$HOME/.tmux.conf" ]; then
    pass "~/.tmux.conf present"
else
    fail "~/.tmux.conf missing"
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for mod in "$REPO_DIR"/claude/mods/*/; do
    name="$(basename "$mod")"
    if [ "$(readlink "$HOME/.claude/mods/$name")" = "$REPO_DIR/claude/mods/$name" ]; then
        pass "claude mod $name linked"
    else
        fail "claude mod $name not linked into ~/.claude/mods"
    fi
    if grep -Fq "~/.claude/mods/$name" "$HOME/.claude/settings.json" 2>/dev/null; then
        pass "claude mod $name enabled"
    else
        fail "claude mod $name missing from CLAUDE_CODE_PLUGIN_DIRS"
    fi
done

echo "== OpenCode =="
check_cmd opencode
OPENCODE_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
for name in opencode.json cli.json AGENTS.md mistral-vibe; do
    if [ "$(readlink "$OPENCODE_CONFIG_DIR/$name" 2>/dev/null)" = "$REPO_DIR/opencode/$name" ]; then
        pass "OpenCode $name linked to the repo"
    else
        fail "OpenCode $name not linked to the repo"
    fi
done
if [ -d "$REPO_DIR/opencode/mistral-vibe/node_modules/zod" ]; then
    pass "OpenCode Mistral Vibe plugin dependencies installed"
else
    fail "OpenCode Mistral Vibe plugin dependencies missing (run setup_opencode.sh)"
fi
if [ "$OS" = "Darwin" ]; then
    if [ "$(readlink "$OPENCODE_CONFIG_DIR/opencode.jsonc" 2>/dev/null)" = "$REPO_DIR/opencode/macos.json" ]; then
        pass "OpenCode macOS overlay linked to the repo"
    else
        fail "OpenCode macOS overlay (opencode.jsonc) not linked to the repo"
    fi
    # OpenCode merges opencode.json with opencode.jsonc, jsonc winning.
    OPENCODE_CONFIG_FILES=("$OPENCODE_CONFIG_DIR/opencode.json" "$OPENCODE_CONFIG_DIR/opencode.jsonc")
else
    OPENCODE_CONFIG_FILES=("$OPENCODE_CONFIG_DIR/opencode.json")
fi
if jq -s -e --arg os "$OS" '
    (.[0] * (.[1] // {})) as $c |
    ($c.mcp.servers | type == "object") and
    (((($c.providers // {}) | has("omlx")) == ($os == "Darwin")))
' "${OPENCODE_CONFIG_FILES[@]}" &>/dev/null; then
    pass "OpenCode config present with the expected platform settings"
else
    fail "OpenCode config missing or oMLX does not match this platform"
fi

echo "== Herdr =="
check_cmd herdr
HERDR_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"
if [ "$(readlink "$HERDR_CONFIG_DIR/config.toml" 2>/dev/null)" = "$REPO_DIR/herdr/config.toml" ]; then
    pass "Herdr config.toml linked to the repo"
else
    fail "Herdr config.toml not linked to the repo"
fi
if grep -q "herdr-mistral-vibe" "$HERDR_CONFIG_DIR/plugins.json" 2>/dev/null; then
    pass "Herdr mistral-vibe plugin installed"
else
    fail "Herdr mistral-vibe plugin missing"
fi
if grep -q "BEGIN HERDR-MISTRAL-VIBE" "$HOME/.vibe/hooks.toml" 2>/dev/null; then
    pass "Mistral Vibe herdr hooks installed"
else
    fail "Mistral Vibe herdr hooks missing from ~/.vibe/hooks.toml"
fi

if command -v codegraph &>/dev/null; then
    pass "codegraph installed"
else
    fail "codegraph not found on PATH"
fi

echo "== prompt library =="
check_cmd fzf
check_cmd gum

PDB_LINK="$HOME/.local/bin/pdb"
PDB_RESOLVED="$(command -v pdb 2>/dev/null)"
if [ -z "$PDB_RESOLVED" ]; then
    fail "pdb not found on PATH"
elif [ "$PDB_RESOLVED" != "$PDB_LINK" ]; then
    fail "pdb resolves to $PDB_RESOLVED instead of $PDB_LINK (shadowed by that path)"
elif [ ! -e "$PDB_LINK" ]; then
    fail "$PDB_LINK symlink target missing"
else
    pass "pdb ($PDB_LINK)"
fi

echo "== containers =="
if [ "$OS" = "Darwin" ]; then
    if brew list --cask orbstack &>/dev/null; then
        pass "OrbStack installed"
    else
        fail "OrbStack not installed"
    fi
fi

if command -v docker &>/dev/null; then
    if docker info &>/dev/null; then
        pass "docker daemon reachable"
    else
        fail "docker installed but daemon not reachable (is OrbStack/Docker running?)"
    fi
else
    fail "docker not found on PATH"
fi

echo "=================="
if [ "$FAIL" -eq 0 ]; then
    echo "All checks passed."
else
    echo "Some checks failed, see above."
fi

exit $FAIL
