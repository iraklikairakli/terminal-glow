#!/usr/bin/env bash
# terminal-glow — desktop notification + sound for Claude Code and Codex.
#   Claude Code hooks (JSON on stdin):
#     Stop          → "answer is ready" + the first line of Claude's reply
#     Notification  → Claude needs permission / is waiting for you
#   Codex `notify` (JSON as the last argument):
#     agent-turn-complete → "answer is ready" + the first line of Codex's reply
# Stays quiet while a terminal window is focused (you're already looking),
# unless GLOW_NOTIFY_ALWAYS=1.
agent=Claude
if [ $# -gt 0 ]; then          # Codex passes the JSON as the last argument
  input=${!#}; agent=Codex
  # normalise to the Claude hook shape used below
  input=$(jq -c 'if .type == "agent-turn-complete"
                 then {hook_event_name: "Stop", cwd, last_assistant_message: .["last-assistant-message"]}
                 else {hook_event_name: (.type // "")} end' <<<"$input" 2>/dev/null) || exit 0
else
  input=$(cat)
fi
[ -f "$HOME/.config/terminal-glow/config.sh" ] && . "$HOME/.config/terminal-glow/config.sh"
[ "${GLOW_NOTIFY:-1}" = "0" ] && exit 0

IFS=$'\x1f' read -r event cwd transcript ntype < <(
  jq -r '[.hook_event_name, .cwd, .transcript_path, .notification_type]
         | map(. // "" | tostring | gsub("[\u001f\n]"; " ")) | join("\u001f")' <<<"$input" 2>/dev/null)
message=$(jq -r '.message // empty' <<<"$input" 2>/dev/null)
proj=$(basename "${cwd:-$PWD}"); [ "$cwd" = "$HOME" ] && proj="~"

# "Claude is waiting for your input" arrives ~1 min after every Stop — the Stop
# notification already covered it, so skip it unless asked for.
if [ "$event" = Notification ] && [ "${GLOW_NOTIFY_IDLE:-0}" != 1 ]; then
  [ "$ntype" = idle_prompt ] && exit 0
  [ -z "$ntype" ] && [[ "$message" == *"waiting for your input"* ]] && exit 0
fi

# Skip if a terminal is the focused window (X11 only; on Wayland we can't tell).
if [ "${GLOW_NOTIFY_ALWAYS:-0}" != "1" ] && [ -n "${DISPLAY:-}" ] && command -v xprop >/dev/null; then
  win=$(xprop -root _NET_ACTIVE_WINDOW 2>/dev/null | awk '{print $NF}')
  if [ -n "$win" ] && [ "$win" != "0x0" ]; then
    cls=$(xprop -id "$win" WM_CLASS 2>/dev/null)
    grep -qiE 'terminal|kitty|alacritty|ghostty|wezterm|konsole|tilix|terminator|xterm|foot|warp' <<<"$cls" && exit 0
  fi
fi

sounds=/usr/share/sounds/freedesktop/stereo
if [ "${GLOW_LANG:-en}" = "ka" ]; then
  t_done="✅ $agent დაასრულა"; m_done="პასუხი მზადაა"; t_wait="🔔 $agent გელოდება"
else
  t_done="✅ $agent is done"; m_done="Your answer is ready"; t_wait="🔔 $agent needs you"
fi

# jq filter: first non-blank line of a reply, markdown stripped, ≤160 chars
CLEAN='split("\n") | map(gsub("[`*]"; "") | sub("^[\\s#>-]+"; "") | select(test("\\S"))) | first // empty
       | if length > 160 then .[:159] + "…" else . end'

# First line of the last assistant text in the transcript (best effort).
last_reply() {
  local direct; direct=$(jq -r '.last_assistant_message // empty | strings' <<<"$input" 2>/dev/null)
  [ -n "$direct" ] && { jq -Rrs "$CLEAN" <<<"$direct"; return; }
  [ -n "$transcript" ] && [ -f "$transcript" ] || return
  tail -n 300 "$transcript" 2>/dev/null | jq -Rr 'fromjson? // empty' 2>/dev/null | jq -rs '
      [ .[] | select(.type == "assistant" and (.isSidechain | not))
            | .message.content
            | if type == "string" then . else (map(select(.type == "text") | .text) | join("\n")) end
            | select(test("\\S")) ] | last // empty | '"$CLEAN" 2>/dev/null
}

case "$event" in
  Stop)
    title="$t_done · $proj"; body=$(last_reply); body=${body:-$m_done}
    sound="$sounds/complete.oga"; urgency=normal ;;
  Notification)
    title="$t_wait · $proj"; body=$message
    sound="$sounds/message-new-instant.oga"; urgency=critical ;;
  *) exit 0 ;;
esac

# notify-send bodies are Pango markup — escape it so "<" or "&" don't break it
# (replacements are quoted: in bash ≥5.2 a bare & there means "the matched text")
esc() { local s=${1//&/"&amp;"}; s=${s//</"&lt;"}; printf '%s' "${s//>/"&gt;"}"; }

command -v notify-send >/dev/null && \
  notify-send -a "${agent/Claude/Claude Code}" -i utilities-terminal -u "$urgency" -t 8000 "$title" "$(esc "$body")" 2>/dev/null
[ "${GLOW_SOUND:-1}" = "1" ] && command -v paplay >/dev/null && [ -f "$sound" ] && \
  (paplay "$sound" >/dev/null 2>&1 &)
exit 0
