# ✨ terminal-glow

A beautiful, cozy terminal for people who live in **zsh**, **Claude Code** and **Codex** — in one command, and fully reversible.

![terminal-glow](screenshots/hero.png)

## What you get

| | |
|---|---|
| 🎨 **Catppuccin Mocha** | A new GNOME Terminal profile (your old one is left untouched), soft pastel colors, slight transparency, inner padding |
| 🔤 **Nerd Font** | DejaVu Sans Mono Nerd Font — icons plus wide Unicode coverage (incl. Georgian, Cyrillic, Greek) |
| 🚀 **Starship prompt** | Directory, git branch & status, ☸ Kubernetes context, Python/Node/Go versions, command duration, clock — segments appear only when relevant |
| 🤖 **Claude Code status line** | Model · effort · ⚡fast · output style · dir · git branch ⇡⇣ ✎ · ☸ k8s · context-window bar · lines ± · **5h / 7d usage %** with reset time · ≈cost · duration |
| 🧠 **Codex** | Catppuccin theme, a status line (model · reasoning · dir · git · context · 5h / weekly limits) and a live tab title — set in `~/.codex/config.toml`, your own settings win |
| 🔔 **Notifications** | Desktop notification + sound when Claude or Codex finishes (with the first line of the reply) or Claude needs your permission — only while you're *not* looking at the terminal |
| 🏷️ **Tab titles** | Tabs running Claude are named `🤖 project` so you can tell them apart |
| 🧰 **Modern CLI** | `eza` (ls with icons), `bat` (cat with colors), `fzf` (Ctrl+R / Ctrl+T / Alt+C), `zoxide` (`z name`), `btop`, autosuggestions & syntax highlighting |
| 👋 **Greeting** | One short line in new terminals: `🌙 Good evening, you · 19:48 · ☸ context` |
| 🩺 **`terminal-glow` command** | `doctor` checks the setup, `preview` shows the status line, `notify-test`, `set lang ka` … |

### 🤖 Claude Code status line

![Claude Code status line](screenshots/status.png)

Model · effort · ⚡fast · directory · git · ☸ k8s · context-window bar · lines ± · **5h / 7d usage** with reset time · ≈cost · session time. Colors go green → yellow → red as the context window or usage limits fill up. The cost is Claude Code's API-price estimate — on a Pro/Max subscription you are not billed per token.

### 🧠 Codex

Codex's status line is built from its own items, so terminal-glow configures it rather than replacing it:

```toml
notify = ["~/.config/terminal-glow/claude/notify.sh"]   # ✅ Codex is done · project
[tui]
theme = "catppuccin-mocha"
status_line = ["model-with-reasoning", "fast-mode", "current-dir", "git-branch",
               "context-used", "five-hour-limit", "weekly-limit"]
terminal_title = ["run-state", "project-name"]
```

Every line it adds ends in `# terminal-glow`. Anything you already set (your own `notify`, `status_line`, `theme` …) is kept. Respects `$CODEX_HOME`.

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
./install.sh --no-codex       # don't touch Codex settings
```

Running `./install.sh` again is safe — it updates files without duplicating anything, keeps your language and settings, and won't overwrite a `starship.toml` you edited (the new default is saved as `~/.config/terminal-glow/starship.toml.new`).

Check that everything is wired up:

```bash
terminal-glow doctor
```

## Uninstall

```bash
./uninstall.sh                # add --keep-font to keep the font
```

Restores your previous GNOME Terminal profile, `~/.zshrc`, `starship.toml`, Claude Code `statusLine`/hooks and Codex `config.toml` exactly as they were. Apt packages are left installed.

## Configure

From the shell:

```bash
terminal-glow set lang ka          # en | ka
terminal-glow set sound off
terminal-glow set cost off         # hide the ≈$ estimate (e.g. on a subscription)
terminal-glow preview              # see the status line
terminal-glow notify-test          # see / hear a notification
terminal-glow config               # open config.sh in $EDITOR
```

or edit `~/.config/terminal-glow/config.sh` directly:

```bash
GLOW_LANG=en           # en | ka
GLOW_GREETING=1        # one-line greeting in new terminals
GLOW_NOTIFY=1          # desktop notifications from Claude Code
GLOW_SOUND=1           # sound with notifications
GLOW_NOTIFY_ALWAYS=0   # 1 = notify even when a terminal is focused
GLOW_NOTIFY_IDLE=0     # 1 = also notify on "Claude is waiting for your input" (repeats Stop)
GLOW_SL_K8S=1          # Kubernetes context in the Claude status line
GLOW_SL_COST=1         # ≈API cost estimate in the Claude status line
```

Prompt: edit `~/.config/starship.toml` ([docs](https://starship.rs/config/)).

### What it changes

- `~/.zshrc` — **one line** that sources `~/.config/terminal-glow/glow.zsh`
- `~/.config/terminal-glow/` — all scripts and settings
- `~/.config/starship.toml` — prompt (your old one is backed up)
- `~/.config/gtk-3.0/gtk.css` — a marked block with terminal padding
- GNOME Terminal — a new profile `✨ terminal-glow`, set as default
- `~/.claude*/settings.json` — `statusLine` + `Stop`/`Notification` hooks (your other hooks are kept)
- `~/.codex/config.toml` — `notify` + a few `[tui]` keys, each line marked `# terminal-glow`
- `~/.local/share/fonts/terminal-glow/` — the font
- `~/.local/bin/terminal-glow` — the helper command (a symlink)

Backups live in `~/.config/terminal-glow/state/`.

### Using your own `claude` wrappers

`glow.zsh` defines `claude` as a wrapper that sets the tab title. If you have your own wrappers (e.g. separate work/personal profiles), call `_glow_claude <label>`:

```zsh
claude-work() { CLAUDE_CONFIG_DIR="$HOME/.claude-work" _glow_claude work "$@" }
```

If you already have an `alias claude=…`, terminal-glow leaves it alone.

## Development

```bash
tests/run.sh      # ~175 checks in a throw-away $HOME: status line, notifications, Codex config,
                  # install → reinstall → uninstall round trip, zsh startup
```

## License

MIT
