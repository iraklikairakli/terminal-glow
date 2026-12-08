# ✨ terminal-glow

A beautiful, cozy terminal for people who live in **zsh** and **Claude Code** — in one command, and fully reversible.

![terminal-glow](screenshots/hero.png)

## What you get

| | |
|---|---|
| 🎨 **Catppuccin Mocha** | A new GNOME Terminal profile (your old one is left untouched), soft pastel colors, slight transparency, inner padding |
| 🔤 **Nerd Font** | DejaVu Sans Mono Nerd Font — icons plus wide Unicode coverage (incl. Georgian, Cyrillic, Greek) |
| 🚀 **Starship prompt** | Directory, git branch & status, ☸ Kubernetes context, Python/Node/Go versions, command duration, clock — segments appear only when relevant |
| 🤖 **Claude Code status line** | Model · effort · ⚡fast · dir · git · ☸ k8s · context-window bar · lines ± · **5h / 7d usage %** with reset time · ≈cost · duration |
| 🔔 **Notifications** | Desktop notification + sound when Claude finishes or needs your permission — only while you're *not* looking at the terminal |
| 🏷️ **Tab titles** | Tabs running Claude are named `🤖 project` so you can tell them apart |
| 🧰 **Modern CLI** | `eza` (ls with icons), `bat` (cat with colors), `fzf` (Ctrl+R / Ctrl+T / Alt+C), `zoxide` (`z name`), `btop`, autosuggestions & syntax highlighting |
| 👋 **Greeting** | One short line in new terminals: `🌙 Good evening, you · 19:48 · ☸ context` |

### 🤖 Claude Code status line

![Claude Code status line](screenshots/status.png)

Model · effort · ⚡fast · directory · git · ☸ k8s · context-window bar · lines ± · **5h / 7d usage** with reset time · ≈cost · session time. Colors go green → yellow → red as the context window or usage limits fill up. The cost is Claude Code's API-price estimate — on a Pro/Max subscription you are not billed per token.

### 🔍 fzf everywhere

`Ctrl+T` finds files with a live preview, `Ctrl+R` searches your history, `Alt+C` jumps into a directory.

![fzf](screenshots/fzf.png)

## Install

Requirements: Ubuntu / Debian (apt), zsh. GNOME Terminal and Claude Code are optional — those steps are skipped if absent.

```bash
git clone https://github.com/iraklikairakli/terminal-glow.git
cd terminal-glow
./install.sh
```

Then **close all terminal windows and open a new one**, and restart Claude Code.

Options:

```bash
./install.sh --lang en        # greeting & notification language: en (English) or ka (Georgian)
./install.sh --no-packages    # don't apt-install anything
./install.sh --no-font        # skip the Nerd Font download
./install.sh --no-gnome       # don't touch GNOME Terminal
./install.sh --no-claude      # don't touch Claude Code settings
```

Running `./install.sh` again is safe — it updates files without duplicating anything.

## Uninstall

```bash
./uninstall.sh                # add --keep-font to keep the font
```

Restores your previous GNOME Terminal profile, `~/.zshrc`, `starship.toml` and Claude Code `statusLine`/hooks exactly as they were. Apt packages are left installed.

## Configure

`~/.config/terminal-glow/config.sh`:

```bash
GLOW_LANG=en           # en | ka
GLOW_GREETING=1        # one-line greeting in new terminals
GLOW_NOTIFY=1          # desktop notifications from Claude Code
GLOW_SOUND=1           # sound with notifications
GLOW_NOTIFY_ALWAYS=0   # 1 = notify even when a terminal is focused
```

Prompt: edit `~/.config/starship.toml` ([docs](https://starship.rs/config/)).

### What it changes

- `~/.zshrc` — **one line** that sources `~/.config/terminal-glow/glow.zsh`
- `~/.config/terminal-glow/` — all scripts and settings
- `~/.config/starship.toml` — prompt (your old one is backed up)
- `~/.config/gtk-3.0/gtk.css` — a marked block with terminal padding
- GNOME Terminal — a new profile `✨ terminal-glow`, set as default
- `~/.claude*/settings.json` — `statusLine` + `Stop`/`Notification` hooks (your other hooks are kept)
- `~/.local/share/fonts/terminal-glow/` — the font

Backups live in `~/.config/terminal-glow/state/`.

### Using your own `claude` wrappers

`glow.zsh` defines `claude` as a wrapper that sets the tab title. If you have your own wrappers (e.g. separate work/personal profiles), call `_glow_claude <label>`:

```zsh
claude-work() { CLAUDE_CONFIG_DIR="$HOME/.claude-work" _glow_claude work "$@" }
```

## License

MIT
