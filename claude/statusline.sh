#!/usr/bin/env bash
# terminal-glow — Claude Code status line (Catppuccin Mocha)
# Claude Code pipes a JSON blob on stdin; we print one colored line.
input=$(cat)
j() { jq -r "$1 // empty" <<<"$input" 2>/dev/null; }

# ── data ────────────────────────────────────────────────────────────
model=$(j '.model.display_name')
effort=$(j '.effort | if type=="object" then .level else . end')
fast=$(j '.fast_mode | if type=="object" then .enabled else . end')
dir=$(j '.workspace.current_dir'); [ -z "$dir" ] && dir=$(j '.cwd')
cost=$(j '.cost.total_cost_usd')
dur_ms=$(j '.cost.total_duration_ms')
added=$(j '.cost.total_lines_added')
removed=$(j '.cost.total_lines_removed')
ctx_pct=$(j '.context_window.used_percentage')
if [ -z "$ctx_pct" ]; then
  used=$(j '.context_window.current_usage | (.input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens)')
  size=$(j '.context_window.context_window_size')
  [ -n "$used" ] && [ -n "$size" ] && [ "$size" -gt 0 ] 2>/dev/null && ctx_pct=$(( used * 100 / size ))
fi

# ── colors ──────────────────────────────────────────────────────────
c() { printf '\033[38;2;%sm' "$1"; }
R=$'\033[0m'; B=$'\033[1m'
MAUVE=$(c "203;166;247"); BLUE=$(c "137;180;250"); PINK=$(c "245;194;231")
GREEN=$(c "166;227;161"); YELLOW=$(c "249;226;175"); RED=$(c "243;139;168")
PEACH=$(c "250;179;135"); SAPP=$(c "116;199;236"); LAV=$(c "180;190;254")
DIM=$(c "108;112;134")
SEP=" ${DIM}│${R} "
level() {  # $1=percent used → color (green <50, yellow <80, red)
  if   (( $1 < 50 )); then printf '%s' "$GREEN"
  elif (( $1 < 80 )); then printf '%s' "$YELLOW"
  else                     printf '%s' "$RED"; fi
}

# ── model · effort · fast ───────────────────────────────────────────
out="${MAUVE}${B}"$'\U000f06a9'" ${model:-Claude}${R}"
if [ -n "$effort" ]; then
  case "$effort" in
    low)        e="○" ;;
    medium)     e="◐" ;;
    high)       e="●" ;;
    xhigh|max)  e="◉" ;;
    *)          e="◆" ;;
  esac
  out+=" ${LAV}${e} ${effort}${R}"
fi
[ "$fast" = "true" ] && out+=" ${YELLOW}${B}⚡fast${R}"

# ── directory ───────────────────────────────────────────────────────
if [ -n "$dir" ]; then
  short=${dir/#$HOME/\~}
  IFS='/' read -ra parts <<<"$short"
  (( ${#parts[@]} > 3 )) && short="…/${parts[-2]}/${parts[-1]}"
  out+="${SEP}${BLUE}"$''" ${short}${R}"
fi

# ── git ─────────────────────────────────────────────────────────────
if [ -n "$dir" ] && branch=$(git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null) && [ -n "$branch" ]; then
  dirty=$(git -C "$dir" --no-optional-locks status --porcelain 2>/dev/null | wc -l)
  g="${PINK}"$''" ${branch}"
  (( dirty > 0 )) && g+=" ${YELLOW}✎${dirty}"
  out+="${SEP}${g}${R}"
fi

# ── kubernetes context ──────────────────────────────────────────────
if command -v kubectl >/dev/null 2>&1; then
  kctx=$(kubectl config current-context 2>/dev/null)
  [ -n "$kctx" ] && out+="${SEP}${SAPP}☸ ${kctx}${R}"
fi

# ── context window bar ──────────────────────────────────────────────
if [ -n "$ctx_pct" ]; then
  p=${ctx_pct%.*}; (( p > 100 )) && p=100
  filled=$(( (p + 9) / 10 )); bar=""
  for ((i=0; i<10; i++)); do (( i < filled )) && bar+="▰" || bar+="▱"; done
  out+="${SEP}$(level "$p")${bar} ${p}%${R}"
fi

# ── lines changed ───────────────────────────────────────────────────
if [ -n "$added" ] && (( added + ${removed:-0} > 0 )); then
  out+="${SEP}${GREEN}+${added}${R} ${RED}-${removed:-0}${R}"
fi

# ── subscription limits: % used (5h session, 7 day) ─────────────────
lim() {  # $1=label $2=used% $3=reset epoch $4=date format
  [ -z "$2" ] && return
  local used=${2%.*} r=""
  [ -n "$3" ] && r=" ${DIM}↻$(date -d "@$3" "+$4" 2>/dev/null)"
  out+="${SEP}${DIM}$1 $(level "$used")${B}${used}%${R}${r}${R}"
}
lim "5h" "$(j '.rate_limits.five_hour.used_percentage')" "$(j '.rate_limits.five_hour.resets_at')" "%H:%M"
lim "7d" "$(j '.rate_limits.seven_day.used_percentage')" "$(j '.rate_limits.seven_day.resets_at')" "%a %H:%M"

# ── estimated cost (API-equivalent, not a bill) & duration ──────────
[ -n "$cost" ] && out+="${SEP}${PEACH}≈\$$(printf '%.2f' "$cost")${R}"
if [ -n "$dur_ms" ]; then
  m=$(( dur_ms / 60000 ))
  if (( m >= 60 )); then t="$((m/60))h$((m%60))m"; else t="${m}m"; fi
  out+="${SEP}${DIM}"$''" ${t}${R}"
fi

printf '%s' "$out"
