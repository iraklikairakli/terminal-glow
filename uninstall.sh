#!/usr/bin/env bash
# ✨ terminal-glow uninstaller — reverts everything install.sh changed.
# Installed apt packages are kept (other things may use them).
# Usage: ./uninstall.sh [--keep-font]
set -uo pipefail

DEST="$HOME/.config/terminal-glow"
STATE="$DEST/state"
KEEP_FONT=0
for a in "$@"; do
  case "$a" in
    --keep-font) KEEP_FONT=1 ;;
    -h|--help) sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $a" >&2; exit 1 ;;
  esac
done

P=$'\033[38;2;203;166;247m' G=$'\033[38;2;166;227;161m' Y=$'\033[38;2;249;226;175m'
D=$'\033[38;2;108;112;134m' Bo=$'\033[1m' R=$'\033[0m'
step() { printf '\n%s%s▸ %s%s\n' "$P" "$Bo" "$*" "$R"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$R" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$R" "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

printf '%s%s\n  ✨ terminal-glow — uninstall%s\n' "$P" "$Bo" "$R"
[ -d "$DEST" ] || { warn "terminal-glow is not installed (no $DEST)"; exit 0; }

# ── zsh ─────────────────────────────────────────────────────────────
step "Shell"
if [ -f "$HOME/.zshrc" ] && grep -qF "# terminal-glow" "$HOME/.zshrc"; then
  cp "$HOME/.zshrc" "$HOME/.zshrc.before-terminal-glow-uninstall"
  sed -i '/# terminal-glow$/d' "$HOME/.zshrc"
  # we added a newline to a file that had none — take it back off
  if [ -f "$STATE/zshrc-added-newline" ] && [ -s "$HOME/.zshrc" ] && [ -z "$(tail -c1 "$HOME/.zshrc")" ]; then
    truncate -s -1 "$HOME/.zshrc"
  fi
  ok "removed the terminal-glow line from ~/.zshrc"
fi
if [ -f "$STATE/starship.toml.bak" ]; then
  cp "$STATE/starship.toml.bak" "$HOME/.config/starship.toml"; ok "restored your previous starship.toml"
elif grep -q "# terminal-glow" "$HOME/.config/starship.toml" 2>/dev/null; then
  rm -f "$HOME/.config/starship.toml"; ok "removed starship.toml"
fi
if [ -f "$STATE/installed-starship" ] && [ -x "$HOME/.local/bin/starship" ]; then
  rm -f "$HOME/.local/bin/starship"; ok "removed starship binary"
fi

# ── GNOME Terminal ──────────────────────────────────────────────────
step "GNOME Terminal"
if [ -f "$STATE/gnome-profile-id" ] && have gsettings && have dconf; then
  id=$(cat "$STATE/gnome-profile-id")
  prev=$(cat "$STATE/gnome-prev-default" 2>/dev/null || true)
  list=$(gsettings get org.gnome.Terminal.ProfilesList list)
  newlist=$(sed -e "s/, '$id'//; s/'$id', //; s/'$id'//" <<<"$list")
  [ "$newlist" = "[]" ] && newlist="@as []"
  # previous default if it still exists, otherwise the first remaining profile
  [ -n "$prev" ] && [[ "$newlist" == *"'$prev'"* ]] || prev=$(grep -oE "[0-9a-f-]{36}" <<<"$newlist" | head -n1)
  [ -n "$prev" ] && gsettings set org.gnome.Terminal.ProfilesList default "$prev"
  gsettings set org.gnome.Terminal.ProfilesList list "$newlist"
  dconf reset -f "/org/gnome/terminal/legacy/profiles:/:$id/"
  ok "removed '✨ terminal-glow' profile, restored your previous default"
fi
css="$HOME/.config/gtk-3.0/gtk.css"
if [ -f "$css" ] && grep -q "terminal-glow:start" "$css"; then
  sed -i '/terminal-glow:start/,/terminal-glow:end/d' "$css"
  [ -s "$css" ] || rm -f "$css"
  ok "removed window padding"
fi

# ── Claude Code ─────────────────────────────────────────────────────
step "Claude Code"
if have jq; then
  for f in "$HOME/.claude/settings.json" "${CLAUDE_CONFIG_DIR:+$CLAUDE_CONFIG_DIR/settings.json}" "$HOME"/.claude-*/settings.json; do
    if [ -z "$f" ] || [ ! -f "$f" ] || ! grep -q "terminal-glow" "$f"; then continue; fi
    jq empty "$f" 2>/dev/null || { warn "$f is not valid JSON — remove terminal-glow entries by hand"; continue; }
    tag=$(basename "$(dirname "$f")")
    prev="null"; [ -f "$STATE/$tag.statusLine.json" ] && prev=$(cat "$STATE/$tag.statusLine.json")
    tmp=$(mktemp)
    jq --argjson prev "$prev" '
      def strip: map(select((.hooks // []) | all((.command // "") | contains("terminal-glow") | not)));
      (if (.statusLine.command // "" | contains("terminal-glow"))
         then (if $prev == null then del(.statusLine) else .statusLine = $prev end) else . end)
      | if .hooks then
          .hooks.Stop |= (if . then strip else . end)
          | .hooks.Notification |= (if . then strip else . end)
          | .hooks |= with_entries(select(.value != null and .value != []))
          | if .hooks == {} then del(.hooks) else . end
        else . end
    ' "$f" > "$tmp" && cat "$tmp" > "$f" && ok "$f"   # cat keeps symlinks intact
    rm -f "$tmp"
  done
else
  warn "jq not found — remove statusLine/hooks mentioning terminal-glow from ~/.claude/settings.json by hand"
fi

# ── Codex ───────────────────────────────────────────────────────────
cf="${CODEX_HOME:-$HOME/.codex}/config.toml"
if [ -f "$cf" ] && grep -q "# terminal-glow" "$cf"; then
  step "Codex"
  if have python3 && [ -f "$DEST/codex/configure.py" ]; then
    if python3 "$DEST/codex/configure.py" uninstall "$cf"; then
      ok "$cf"
      if [ -f "$STATE/codex-config-created" ] && [ ! -s "$cf" ]; then rm -f "$cf"; fi
    else
      warn "could not clean $cf — remove the lines ending in '# terminal-glow' by hand"
    fi
  else
    sed -i '/# terminal-glow$/d' "$cf" && ok "$cf"
  fi
fi

# ── font & files ────────────────────────────────────────────────────
step "Files"
if [ "$KEEP_FONT" = 0 ] && [ -d "$HOME/.local/share/fonts/terminal-glow" ]; then
  rm -rf "$HOME/.local/share/fonts/terminal-glow"; fc-cache -f >/dev/null 2>&1; ok "removed font"
fi
[ -L "$HOME/.local/bin/terminal-glow" ] && rm -f "$HOME/.local/bin/terminal-glow" && ok "removed terminal-glow command"
rm -rf "$DEST"
ok "removed ~/.config/terminal-glow"

printf '\n%s%s  Done.%s Open a new terminal window and restart Claude Code.\n' "$G" "$Bo" "$R"
printf '  %sApt packages (fzf, bat, eza, …) were left installed.%s\n\n' "$D" "$R"
