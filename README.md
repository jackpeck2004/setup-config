# Dev setup

Scripts to set up a dev machine from scratch. Supports macOS, Ubuntu and Fedora.
Every script is idempotent, so re-running `setup.sh` is safe.

## What you get

| Script | Does |
| --- | --- |
| `setup.sh` | Entry point. Installs base packages, then runs everything below |
| `setup_zsh.sh` | oh-my-zsh with the `gentoo` theme |
| `setup_python.sh` | `uv` and a default Python |
| `setup_node.sh`, `install_pnpm.sh` | `fnm` and `pnpm` |
| `install_nvim.sh`, `setup_nvim.sh` | Neovim and the LazyVim config (cloned over SSH) |
| `setup_alias.sh` | Symlinks `~/.config/alias` to the `alias` file in this repo |
| `setup_tmux.sh` | `~/.tmux.conf` |
| `setup_claude.sh` | Symlinks the Claude Code mods in `claude/mods/` and `keybindings.json`, and enables the mods in `~/.claude/settings.json` |
| `setup_opencode.sh` | Installs OpenCode 2 if needed and symlinks the global settings in `opencode/` into the local config directory, adding the oMLX overlay on macOS only |
| `setup_herdr.sh` | Installs Herdr if needed (Homebrew on macOS, the official installer on Linux), symlinks `herdr/config.toml`, and installs the `herdr-mistral-vibe` plugin with its Mistral Vibe hooks |
| `setup_git_worktrees.sh` | Bare-clone helper and git defaults |
| `setup_docker.sh` | OrbStack (macOS) or Docker Engine (Linux) |
| `setup_git_signing.sh` | 1Password SSH commit signing (macOS only) |
| `setup_prompts.sh` | Clones the private prompt-db repo to `~/.config/pdb`, links `pdb` into `~/.local/bin`, installs gum on Linux |
| `setup_macos.sh` | macOS defaults, Dock and tiling shortcuts (macOS only) |
| `check.sh` | Post-setup sanity checks |

## Before you start (all OSes)

`setup_nvim.sh` clones over SSH, so your SSH key must be usable **before** you run `setup.sh`.
The key and the SSH config both live in 1Password. `setup_prompts.sh` also clones over SSH,
since the prompt-db repo it uses is private.

1. Install 1Password (OS-specific steps below) and sign in.
2. In 1Password, open **Settings > Developer** and turn on **Use the SSH agent**.
3. Restore your SSH config from 1Password to `~/.ssh/config`, then lock it down:
   ```bash
   mkdir -p ~/.ssh && chmod 700 ~/.ssh
   chmod 600 ~/.ssh/config
   ```
4. Check the agent works:
   ```bash
   ssh -T git@github.com
   ```
   You should see "Hi <user>! You've successfully authenticated".

This repo and the nvim repo are public, so the repo itself can be cloned over HTTPS.
That avoids needing SSH for the very first clone.

## macOS

1. **Check whether 1Password is already installed.** A company-managed Mac may get it from MDM
   (`ls /Applications/1Password.app`). If not, install it from <https://1password.com/downloads/mac/>
   or your IT self-service app. Do not add a Homebrew cask for it, as it clashes with an MDM install.
2. Install the Xcode Command Line Tools, which also provides `git`:
   ```bash
   xcode-select --install
   ```
3. Do the steps in "Before you start" above.
4. Clone and run:
   ```bash
   mkdir -p ~/.config
   git clone https://github.com/jackpeck2004/setup-config.git ~/.config/pkg
   cd ~/.config/pkg && ./setup.sh
   ```
   Run it from inside the repo, because the scripts call each other by relative path.
5. Open a new terminal so the shell, PATH and Dock changes apply.

On macOS `setup.sh` also:
- installs Homebrew if missing, then only the formulae and casks that are missing (nothing is upgraded);
- sets up git commit signing through 1Password and applies the macOS defaults.

Things to do by hand afterwards:
- Open Raycast and set your hotkeys and extensions by hand. Cloud Sync is a Pro feature and you are on the free plan, so there is nothing to restore automatically (a settings export, if you keep one, is not in this repo).
- Install the apps that are not in `setup.sh` (Claude, Discord, Notion, Tailscale, VS Code, Zoom and so on).
- Set your preferred keyboard layout (usually English International), sleep timers and Dock app order.
- If the Mac is MDM-managed, check that the `defaults` in `setup_macos.sh` stuck, since policies can override them.

## Ubuntu

1. Install git and curl, and 1Password from its `.deb`
   (<https://1password.com/downloads/linux/>):
   ```bash
   sudo apt update && sudo apt install -y git curl
   ```
2. Do the steps in "Before you start" above. On Linux the 1Password agent socket is
   `~/.1password/agent.sock`, so the `IdentityAgent` line in your SSH config must point there,
   not at the macOS `Group Containers` path.
3. Clone and run:
   ```bash
   mkdir -p ~/.config
   git clone https://github.com/jackpeck2004/setup-config.git ~/.config/pkg
   cd ~/.config/pkg && ./setup.sh
   ```
4. Make zsh your login shell, then log out and back in. This also applies the new `docker` group membership:
   ```bash
   chsh -s "$(command -v zsh)"
   ```

## Fedora

Same as Ubuntu, with these differences:

1. Install git and curl with `sudo dnf install -y git curl`, and 1Password from its `.rpm`
   (<https://1password.com/downloads/linux/>).
2. Steps 2 to 4 are identical to Ubuntu.

## After setup

### OpenCode

To set up only OpenCode, run `./setup_opencode.sh`. Open a new
terminal if the installer just added OpenCode to your PATH. Run `/connect` in
OpenCode to sign in to OpenAI and `/mcps` to authorize any MCP servers that need it.
The AWS and Plaud integrations also need `uvx` and `npx`, respectively.

Setup symlinks `opencode.json`, `cli.json` and `AGENTS.md` from this repo into
`${XDG_CONFIG_HOME:-$HOME/.config}/opencode`, so pulling this repo updates the
local OpenCode config on every machine with no re-run. On macOS the oMLX overlay
in `opencode/macos.json` is symlinked as `opencode.jsonc`; OpenCode merges the
two files itself, with the `.jsonc` values winning. Anything replaced is backed
up to a private `.backup.*` directory in the config directory.

Machine-local files are deliberately not linked: `service.json` (credentials),
`tui.jsonc`, the `omlx-api-key` file, and Herdr's plugins stay local. Note that
`cli.json` is now repo-owned, so tools that write CLI preferences (including
`herdr integration install opencode` and OpenCode's own `/config`) write through
the symlink into this repo — review those changes before committing. If you use
Herdr, run `herdr integration install opencode` to restore its plugins.

`opencode/mistral-vibe` is a patched copy of
[opencode-mistral-vibe](https://github.com/itsSivvis/opencode-mistral-vibe) 0.1.7
(commit `c4435c6`, MIT), linked into the config directory and loaded as
`./mistral-vibe`. Upstream only accepts Vibe 3.1.x; this copy adds Vibe 3.2.x and
its OIDC sign-in, and fixes the undefined `nameCounts` crash. Setup installs its
`zod` dependency with `npm`. Run `vibe --setup`, then `/connect` → Mistral Vibe.
The plugin uses Vibe's internal Python API, so a new Vibe minor version can break
it again. Its author reports that since 1 December 2026 Mistral counts this usage
against the API allowance, not the Vibe allowance.

On macOS, start oMLX on `127.0.0.1:8000` and load `Qwen3.8-27B-oQ8e-mtp` to use
it from `/models`. If oMLX requires an API key, put it in `omlx-api-key` in your
local OpenCode config directory and set the file's permissions to `600`. Don't
put the key in this repo. Linux does not get the oMLX provider.

### Herdr

To set up only Herdr, run `./setup_herdr.sh`. It installs Herdr if missing
(Homebrew on macOS; the official installer on Linux, which puts the binary in
`~/.local/bin`), symlinks `herdr/config.toml` from this repo into
`~/.config/herdr`, and installs the `herdr-mistral-vibe` plugin from
<https://github.com/meuble/Herdr-mistral-vibe> (latest default branch; update an
existing install with `herdr plugin update`). The plugin's install action adds a
managed hook block to `~/.vibe/hooks.toml` so Mistral Vibe sessions report their
state to Herdr panes; it is idempotent, preserves your other hooks, and needs
`python3`.

As with OpenCode, anything that writes `config.toml` writes through the symlink
into this repo — review such changes before committing. Logs, sockets, session
state and plugin files under `~/.config/herdr/` stay local. Run `herdr` once to
start the server and finish first-run setup.

### Claude Code sidebar

The `session-switcher` mod lists the agents running in the current session, with
their status and model. To also list every running session above them, turn on
**Show sessions** in `/config` (off by default). `ctrl+x s` or `/sessions` opens it.

### Checks

`check.sh` runs at the end of `setup.sh` and reports anything missing. To re-run it on its own:

```bash
./check.sh
```

Git commit signing and the macOS defaults are skipped on Linux, by design.
