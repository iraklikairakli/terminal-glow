#!/usr/bin/env bash
# ✨ terminal-glow installer — pretty zsh + GNOME Terminal + Claude Code status line
# Usage: ./install.sh [--lang en|ka] [--no-packages] [--no-font] [--no-gnome] [--no-claude] [--no-codex]
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/.config/terminal-glow"
STATE="$DEST/state"
MARK="# terminal-glow"

LANG_OPT="" DO_PKGS=1 DO_FONT=1 DO_GNOME=1 DO_CLAUDE=1 DO_CODEX=1
while [ $# -gt 0 ]; do
  case "$1" in
    --lang) [ $# -ge 2 ] || { echo "--lang needs a value: en | ka" >&2; exit 1; }
            LANG_OPT="$2"; shift ;;
    --lang=*) LANG_OPT="${1#*=}" ;;
    --no-packages) DO_PKGS=0 ;;
    --no-font) DO_FONT=0 ;;
    --no-gnome) DO_GNOME=0 ;;
    --no-claude) DO_CLAUDE=0 ;;
    --no-codex) DO_CODEX=0 ;;
    -h|--help) sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

# ── pretty output ───────────────────────────────────────────────────
P=$'\033[38;2;203;166;247m' G=$'\033[38;2;166;227;161m' Y=$'\033[38;2;249;226;175m'
Bl=$'\033[38;2;137;180;250m' D=$'\033[38;2;108;112;134m' Bo=$'\033[1m' R=$'\033[0m'
step() { printf '\n%s%s▸ %s%s\n' "$P" "$Bo" "$*" "$R"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$R" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$R" "$*"; }
info() { printf '  %s·%s %s%s%s\n' "$D" "$R" "$D" "$*" "$R"; }
have() { command -v "$1" >/dev/null 2>&1; }

printf '%s%s\n  ✨ terminal-glow%s  %scolors · prompt · Claude Code status line%s\n' "$P" "$Bo" "$R" "$D" "$R"

if [ -z "$LANG_OPT" ]; then
  # re-install: keep the language already chosen in config.sh
  cur=$(sed -n 's/^GLOW_LANG=\([a-z]*\).*/\1/p' "$DEST/config.sh" 2>/dev/null | head -n1)
  if [ -t 0 ]; then
    read -rp "  Greeting & notification language [en/ka] (${cur:-en}): " LANG_OPT || true
  fi
  LANG_OPT="${LANG_OPT:-${cur:-en}}"
fi
[[ "$LANG_OPT" == ka || "$LANG_OPT" == en ]] || { echo "--lang must be en or ka" >&2; exit 1; }

mkdir -p "$DEST/claude" "$DEST/codex" "$DEST/bin" "$STATE" "$HOME/.local/bin"

# Rewrite a file in place (keeps symlinks such as a dotfile-managed settings.json intact)
write_over() { cat "$1" > "$2" && rm -f "$1"; }

# ── 1. packages ─────────────────────────────────────────────────────
if [ "$DO_PKGS" = 1 ]; then
  step "Packages"
  if have apt-get; then
    want=(zsh git curl jq fzf bat fd-find eza zoxide btop fastfetch fontconfig xz-utils
          libnotify-bin pulseaudio-utils x11-utils zsh-autosuggestions zsh-syntax-highlighting)
    avail=()
    for p in "${want[@]}"; do apt-cache show "$p" >/dev/null 2>&1 && avail+=("$p"); done
    info "installing: ${avail[*]}"
    sudo apt-get update -qq >/dev/null 2>&1 || warn "apt-get update reported problems (often unrelated third-party repos), continuing"
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${avail[@]}" >/dev/null
    ok "apt packages installed"
    for p in "${want[@]}"; do [[ " ${avail[*]} " == *" $p "* ]] || info "not in your apt repos, skipped: $p"; done
  else
    warn "apt-get not found — install zsh, jq, fzf, bat, fd, eza, zoxide yourself"
  fi
  # Debian names some binaries differently
  have batcat && ! have bat && ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat" && ok "bat → batcat"
  have fdfind && ! have fd && ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd" && ok "fd → fdfind"
  if ! have starship && [ ! -x "$HOME/.local/bin/starship" ]; then
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin" >/dev/null
    touch "$STATE/installed-starship"
    ok "starship installed to ~/.local/bin"
  else
    ok "starship already installed"
  fi
fi

# ── 2. Nerd Font with Georgian glyphs ───────────────────────────────
if [ "$DO_FONT" = 1 ]; then
  step "Font (DejaVu Sans Mono Nerd Font — includes Georgian + icons)"
  if fc-list 2>/dev/null | grep -q "DejaVuSansM Nerd Font Mono"; then
    ok "already installed"
  else
    fdir="$HOME/.local/share/fonts/terminal-glow"
    mkdir -p "$fdir"
    curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DejaVuSansMono.tar.xz | tar -xJ -C "$fdir"
    fc-cache -f >/dev/null
    ok "installed to $fdir"
  fi
fi

# ── 3. config files ─────────────────────────────────────────────────
step "Config files → ~/.config/terminal-glow"
install -m 644 "$REPO/config/glow.zsh"      "$DEST/glow.zsh"
install -m 755 "$REPO/claude/statusline.sh" "$DEST/claude/statusline.sh"
install -m 755 "$REPO/claude/notify.sh"     "$DEST/claude/notify.sh"
install -m 755 "$REPO/codex/configure.py"   "$DEST/codex/configure.py"
install -m 755 "$REPO/bin/terminal-glow"     "$DEST/bin/terminal-glow"
ln -sfn "$DEST/bin/terminal-glow" "$HOME/.local/bin/terminal-glow"
ok "helper command: terminal-glow (doctor · preview · notify-test · set)"
# every setting: default | comment. Existing values in config.sh are never overwritten.
settings=(
  "GLOW_LANG=$LANG_OPT|en | ka — greeting & notification language"
  "GLOW_GREETING=1|1 = one-line greeting in new terminals"
  "GLOW_NOTIFY=1|1 = desktop notification when Claude finishes / waits"
  "GLOW_SOUND=1|1 = play a sound with the notification"
  "GLOW_NOTIFY_ALWAYS=0|1 = notify even while a terminal window is focused"
  "GLOW_NOTIFY_IDLE=0|1 = also notify on 'Claude is waiting for your input'"
  "GLOW_SL_K8S=1|1 = Kubernetes context in the Claude status line"
  "GLOW_SL_COST=1|1 = ≈API cost estimate in the Claude status line"
)
if [ -f "$DEST/config.sh" ]; then
  sed -i "s/^GLOW_LANG=[a-z]*/GLOW_LANG=$LANG_OPT/" "$DEST/config.sh"
  added=0
  for kv in "${settings[@]}"; do
    grep -q "^${kv%%=*}=" "$DEST/config.sh" && continue
    printf '%-22s # %s\n' "${kv%%|*}" "${kv#*|}" >> "$DEST/config.sh"; added=$((added + 1))
  done
  msg="kept your config.sh (language → $LANG_OPT"
  [ "$added" -gt 0 ] && msg+=", $added new setting(s) added"
  ok "$msg)"
else
  { echo "# terminal-glow settings (shell syntax; read by zsh and the Claude hooks)"
    echo "# change from the shell with:  terminal-glow set <key> <value>"
    for kv in "${settings[@]}"; do printf '%-22s # %s\n' "${kv%%|*}" "${kv#*|}"; done
  } > "$DEST/config.sh"
  ok "wrote config.sh"
fi

# starship prompt — never clobber edits the user made to our starship.toml
sst="$HOME/.config/starship.toml"
if [ -f "$sst" ] && ! grep -q "$MARK" "$sst"; then
  [ -f "$STATE/starship.toml.bak" ] || cp "$sst" "$STATE/starship.toml.bak"
  info "backed up your old starship.toml"
fi
if [ -f "$sst" ] && grep -q "$MARK" "$sst" && [ -f "$STATE/starship.installed.toml" ] \
   && ! cmp -s "$sst" "$STATE/starship.installed.toml" && ! cmp -s "$sst" "$REPO/config/starship.toml"; then
  cp "$REPO/config/starship.toml" "$DEST/starship.toml.new"
  warn "you edited ~/.config/starship.toml — kept it; the new default is in $DEST/starship.toml.new"
else
  install -D -m 644 "$REPO/config/starship.toml" "$sst"
  cp "$REPO/config/starship.toml" "$STATE/starship.installed.toml"
  ok "starship prompt"
fi

# ~/.zshrc hook
touch "$HOME/.zshrc"
if grep -qF "$MARK" "$HOME/.zshrc"; then
  ok "~/.zshrc already loads terminal-glow"
else
  cp "$HOME/.zshrc" "$STATE/zshrc.bak"
  if [ -n "$(tail -c1 "$HOME/.zshrc")" ]; then echo >> "$HOME/.zshrc"; touch "$STATE/zshrc-added-newline"; fi
  printf '[ -f "$HOME/.config/terminal-glow/glow.zsh" ] && source "$HOME/.config/terminal-glow/glow.zsh"  %s\n' "$MARK" >> "$HOME/.zshrc"
  ok "added one line to ~/.zshrc"
fi
if [ "$(basename "${SHELL:-}")" != zsh ]; then
  warn "your login shell is ${SHELL:-unknown}; switch with:  chsh -s \$(command -v zsh)"
fi

# ── 4. GNOME Terminal profile ───────────────────────────────────────
if [ "$DO_GNOME" = 1 ]; then
  step "GNOME Terminal (Catppuccin Mocha profile)"
  if have gsettings && have dconf && gsettings list-schemas 2>/dev/null | grep -qx org.gnome.Terminal.ProfilesList; then
    base=/org/gnome/terminal/legacy/profiles:
    if [ -f "$STATE/gnome-profile-id" ]; then
      id=$(cat "$STATE/gnome-profile-id")
    else
      id=$(cat /proc/sys/kernel/random/uuid)
      echo "$id" > "$STATE/gnome-profile-id"
      gsettings get org.gnome.Terminal.ProfilesList default | tr -d "'" > "$STATE/gnome-prev-default"
    fi
    k="$base/:$id/"
    dconf write "${k}visible-name" "'✨ terminal-glow'"
    dconf write "${k}use-theme-colors" false
    dconf write "${k}background-color" "'#1E1E2E'"
    dconf write "${k}foreground-color" "'#CDD6F4'"
    dconf write "${k}bold-color-same-as-fg" true
    dconf write "${k}cursor-colors-set" true
    dconf write "${k}cursor-background-color" "'#F5E0DC'"
    dconf write "${k}cursor-foreground-color" "'#1E1E2E'"
    dconf write "${k}highlight-colors-set" true
    dconf write "${k}highlight-background-color" "'#585B70'"
    dconf write "${k}highlight-foreground-color" "'#CDD6F4'"
    dconf write "${k}palette" "['#45475A','#F38BA8','#A6E3A1','#F9E2AF','#89B4FA','#F5C2E7','#94E2D5','#BAC2DE','#585B70','#F38BA8','#A6E3A1','#F9E2AF','#89B4FA','#F5C2E7','#94E2D5','#A6ADC8']"
    dconf write "${k}use-system-font" false
    dconf write "${k}font" "'DejaVuSansM Nerd Font Mono 11'"
    dconf write "${k}cell-height-scale" 1.1
    dconf write "${k}use-transparent-background" true
    dconf write "${k}background-transparency-percent" 8
    dconf write "${k}cursor-shape" "'ibeam'"
    dconf write "${k}cursor-blink-mode" "'on'"
    dconf write "${k}audible-bell" false
    list=$(gsettings get org.gnome.Terminal.ProfilesList list)
    if [[ "$list" != *"$id"* ]]; then
      if [[ "$list" == "@as []" || "$list" == "[]" ]]; then list="['$id']"; else list="${list%]}, '$id']"; fi
      gsettings set org.gnome.Terminal.ProfilesList list "$list"
    fi
    gsettings set org.gnome.Terminal.ProfilesList default "$id"
    ok "profile '✨ terminal-glow' created and set as default (your old profile is untouched)"
  else
    info "GNOME Terminal not found — skipped. Use any terminal with the 'DejaVuSansM Nerd Font Mono' font."
  fi

  # inner padding so text doesn't touch the window edge (GTK3 terminals)
  css="$HOME/.config/gtk-3.0/gtk.css"
  mkdir -p "$(dirname "$css")"; touch "$css"
  if ! grep -q "terminal-glow:start" "$css"; then
    printf '/* terminal-glow:start */\nvte-terminal { padding: 10px 14px; }\n/* terminal-glow:end */\n' >> "$css"
    ok "window padding (applies after all terminal windows are closed and reopened)"
  fi
fi

# ── 5. Claude Code: status line + notification hooks ────────────────
if [ "$DO_CLAUDE" = 1 ]; then
  step "Claude Code (status line, notifications)"
  if ! have jq; then
    warn "jq is required for this step — skipped"
  else
    dirs=("$HOME/.claude")
    [ -n "${CLAUDE_CONFIG_DIR:-}" ] && dirs+=("$CLAUDE_CONFIG_DIR")
    for d in "$HOME"/.claude-*/; do [ -f "$d/settings.json" ] && dirs+=("${d%/}"); done
    SL="$DEST/claude/statusline.sh" NT="$DEST/claude/notify.sh"
    while IFS= read -r d; do
      [ -d "$d" ] || continue
      f="$d/settings.json"; [ -s "$f" ] || echo '{}' > "$f"
      if ! jq empty "$f" 2>/dev/null; then
        warn "$f is not valid JSON — left untouched (fix it and re-run)"; continue
      fi
      tag=$(basename "$d")
      [ -f "$STATE/$tag.settings.json.bak" ] || cp "$f" "$STATE/$tag.settings.json.bak"
      # remember a pre-existing (non terminal-glow) status line so uninstall can restore it
      prev=$(jq -c '.statusLine // empty' "$f")
      if [ -n "$prev" ] && [[ "$prev" != *terminal-glow* ]]; then echo "$prev" > "$STATE/$tag.statusLine.json"; fi
      tmp=$(mktemp)
      jq --arg sl "$SL" --arg nt "$NT" '
        def strip: map(select((.hooks // []) | all((.command // "") | contains("terminal-glow") | not)));
        def ours: [{"hooks":[{"type":"command","command":$nt,"timeout":10}]}];
        .statusLine = {"type":"command","command":$sl,"padding":1}
        | .hooks = (.hooks // {})
        | .hooks.Stop         = ((.hooks.Stop // [])         | strip) + ours
        | .hooks.Notification = ((.hooks.Notification // []) | strip) + ours
      ' "$f" > "$tmp" && write_over "$tmp" "$f"
      ok "$d/settings.json"
    done < <(printf '%s\n' "${dirs[@]}" | awk '!seen[$0]++')
    info "restart Claude Code to see the status line"
  fi
fi

# ── 6. Codex: theme, status line, tab title, notifications ──────────
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
if [ "$DO_CODEX" = 1 ] && { [ -d "$CODEX_DIR" ] || have codex; }; then
  step "Codex (theme, status line, tab title, notifications)"
  if ! have python3; then
    warn "python3 is required to edit Codex's config.toml — skipped"
  else
    mkdir -p "$CODEX_DIR"
    cf="$CODEX_DIR/config.toml"
    [ -f "$cf" ] && [ ! -f "$STATE/codex.config.toml.bak" ] && cp "$cf" "$STATE/codex.config.toml.bak"
    [ -f "$cf" ] || touch "$STATE/codex-config-created"
    rc=0; notes=$(python3 "$DEST/codex/configure.py" install "$cf" "$DEST/claude/notify.sh" 2>&1) || rc=$?
    case $rc in
      0) ok "$cf"; [ -n "$notes" ] && while IFS= read -r n; do info "$n"; done <<<"$notes" ;;
      2) warn "$cf is not valid TOML — left untouched (fix it and re-run)" ;;
      *) warn "could not update $cf: $notes" ;;
    esac
    info "restart Codex to see it"
  fi
fi

printf '\n%s%s  ✨ Done!%s Open a %snew terminal window%s (or run: exec zsh).\n' "$G" "$Bo" "$R" "$Bl" "$R"
printf '  %sCheck it: terminal-glow doctor · Settings: terminal-glow set … · Undo: ./uninstall.sh%s\n\n' "$D" "$R"
