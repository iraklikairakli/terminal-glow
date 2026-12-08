#!/usr/bin/env bash
# terminal-glow — desktop notification + sound for Claude Code hooks.
#   Stop          → "answer is ready"
#   Notification  → Claude needs permission / is waiting for you
# Stays quiet while a terminal window is focused (you're already looking),
# unless GLOW_NOTIFY_ALWAYS=1.
input=$(cat)
[ -f "$HOME/.config/terminal-glow/config.sh" ] && . "$HOME/.config/terminal-glow/config.sh"
[ "${GLOW_NOTIFY:-1}" = "0" ] && exit 0

event=$(jq -r '.hook_event_name // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")
proj=$(basename "${cwd:-$PWD}"); [ "$cwd" = "$HOME" ] && proj="~"

# Skip if a terminal is the focused window (X11 only; on Wayland we can't tell).
if [ "${GLOW_NOTIFY_ALWAYS:-0}" != "1" ] && [ -n "$DISPLAY" ] && command -v xprop >/dev/null; then
  win=$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}')
  if [ -n "$win" ] && [ "$win" != "0x0" ]; then
    cls=$(xprop -id "$win" WM_CLASS 2>/dev/null)
    grep -qiE 'terminal|kitty|alacritty|ghostty|wezterm|konsole|tilix|terminator|xterm' <<<"$cls" && exit 0
  fi
fi

sounds=/usr/share/sounds/freedesktop/stereo
if [ "${GLOW_LANG:-en}" = "ka" ]; then
  t_done="✅ Claude დაასრულა"; m_done="პასუხი მზადაა"; t_wait="🔔 Claude გელოდება"
else
  t_done="✅ Claude is done"; m_done="Your answer is ready"; t_wait="🔔 Claude needs you"
fi

case "$event" in
  Stop)
    title="$t_done · $proj"; body="$m_done"; sound="$sounds/complete.oga"; urgency=normal ;;
  Notification)
    title="$t_wait · $proj"; body=$(jq -r '.message // empty' <<<"$input"); sound="$sounds/message-new-instant.oga"; urgency=critical ;;
  *) exit 0 ;;
esac

command -v notify-send >/dev/null && \
  notify-send -a "Claude Code" -i utilities-terminal -u "$urgency" -t 8000 "$title" "$body" 2>/dev/null
[ "${GLOW_SOUND:-1}" = "1" ] && command -v paplay >/dev/null && [ -f "$sound" ] && \
  (paplay "$sound" >/dev/null 2>&1 &)
exit 0
