#!/usr/bin/env bash
# terminal-glow test suite — runs entirely inside a throw-away $HOME.
# Usage: tests/run.sh            (needs: bash, zsh, jq, git)
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SANDBOX=$(mktemp -d)
trap 'rm -rf "$SANDBOX"' EXIT
export HOME="$SANDBOX/home" XDG_CACHE_HOME="$SANDBOX/home/.cache"
unset CLAUDE_CONFIG_DIR CODEX_HOME KUBECONFIG DISPLAY WAYLAND_DISPLAY TMUX TERM_PROGRAM
mkdir -p "$HOME" "$SANDBOX/bin"
export PATH="$SANDBOX/bin:$PATH"
SL="$REPO/claude/statusline.sh" NT="$REPO/claude/notify.sh"

pass=0 fail=0 section=""
G=$'\033[32m' Rd=$'\033[31m' D=$'\033[2m' R=$'\033[0m'
sec()  { section=$1; printf '\n\033[1m%s\033[0m\n' "$1"; }
ok()   { pass=$((pass + 1)); printf '  %s✓%s %s\n' "$G" "$R" "$1"; }
no()   { fail=$((fail + 1)); printf '  %s✗ %s%s\n' "$Rd" "$1" "$R"; [ -n "${2:-}" ] && printf '    %s%s%s\n' "$D" "$2" "$R"; }
strip(){ sed 's/\x1b\[[0-9;]*m//g'; }
has()  { [[ "$2" == *"$3"* ]] && ok "$1" || no "$1" "expected to contain: $3 | got: $2"; }
hasnt(){ [[ "$2" != *"$3"* ]] && ok "$1" || no "$1" "expected NOT to contain: $3 | got: $2"; }
eq()   { [ "$2" = "$3" ] && ok "$1" || no "$1" "expected: $3 | got: $2"; }
sl()   { "$SL" | strip; }

# ════════════════════════════════════════════════════════════════════
sec "status line"
git init -q "$SANDBOX/proj" && git -C "$SANDBOX/proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$SANDBOX/proj" branch -q -M feature/x
echo hi > "$SANDBOX/proj/a.txt"; echo hi > "$SANDBOX/proj/b.txt"
mkdir -p "$HOME/.kube"; printf 'apiVersion: v1\ncurrent-context: "prod-eu"\nkind: Config\n' > "$HOME/.kube/config"
now=$(date +%s)
full=$(jq -n --arg d "$SANDBOX/proj" --argjson now "$now" '{
  model:{display_name:"Opus 5.5"}, effort:{level:"high"}, fast_mode:true, output_style:{name:"Explanatory"},
  workspace:{current_dir:$d},
  cost:{total_cost_usd:1.5, total_duration_ms:5400000, total_lines_added:120, total_lines_removed:14},
  context_window:{used_percentage:42.7},
  rate_limits:{five_hour:{used_percentage:36.4, resets_at:($now+3600)}, seven_day:{used_percentage:91, resets_at:($now+86400)}}}')
out=$(sl <<<"$full")
has "model"                    "$out" "Opus 5.5"
has "effort"                   "$out" "● high"
has "fast mode"                "$out" "⚡fast"
has "output style"             "$out" "✎ Explanatory"
has "git branch"               "$out" "feature/x"
has "dirty count"              "$out" "✎2"
has "k8s context (no kubectl)" "$out" "☸ prod-eu"
has "context bar"              "$out" "▰▰▰▰▰▱▱▱▱▱ 42%"
has "lines changed"            "$out" "+120 -14"
has "5h limit + reset"         "$out" "5h 36% ↻$(date -d "@$((now+3600))" +%H:%M)"
has "7d limit"                 "$out" "7d 91%"
has "cost"                     "$out" "≈\$1.50"
has "duration ≥1h"             "$out" "1h30m"
raw=$("$SL" <<<"$full")
has "7d ≥80% is red"           "$raw" $'\033[38;2;243;139;168m\033[1m91%'

out=$(KUBECONFIG=/nonexistent sl <<<'{}');    eq  "empty JSON → just the default model" "$out" "$(printf '\U000f06a9') Claude"
out=$(sl <<<'not json at all');              has "garbage input doesn't crash" "$out" "Claude"
out=$(sl <<<'{"model":{"display_name":"X"},"output_style":{"name":"default"}}'); hasnt "default output style hidden" "$out" "✎"
out=$(sl <<<'{"context_window":{"current_usage":{"input_tokens":50000,"cache_creation_input_tokens":0,"cache_read_input_tokens":50000},"context_window_size":200000}}')
has "context % computed from tokens" "$out" "50%"
out=$(sl <<<'{"context_window":{"used_percentage":95}}'); has "≥90% warns" "$out" "95% ⚠"
out=$(sl <<<'{"context_window":{"used_percentage":130}}'); has "clamped to 100%" "$out" "▰▰▰▰▰▰▰▰▰▰ 100%"
out=$(sl <<<'{"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":"2030-01-01T15:30:00Z"}}}')
has "ISO reset time" "$out" "↻$(date -d 2030-01-01T15:30:00Z +%H:%M)"
out=$(sl <<<'{"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":"garbage"}}}')
has "bad reset time is dropped" "$out" "5h 10%"; hasnt "…without a dangling ↻" "$out" "↻"
out=$(sl <<<'{"cost":{"total_duration_ms":125000}}'); has "duration <1h" "$out" "2m"
out=$(sl <<<"{\"workspace\":{\"current_dir\":\"$HOME/a/b/c/d\"}}"); has "long dir shortened" "$out" "…/c/d"
out=$(sl <<<"{\"workspace\":{\"current_dir\":\"$HOME\"}}"); has "home shown as ~" "$out" " ~"
out=$(sl <<<"{\"workspace\":{\"current_dir\":\"${HOME}2/x\"}}"); hasnt "\$HOME prefix only on a / boundary" "$out" "~2"
out=$(sl <<<'{"cwd":"/tmp"}'); has "falls back to .cwd" "$out" "/tmp"
out=$(sl <<<"{\"model\":{\"display_name\":\"\$(touch $SANDBOX/pwned)\"}}")
[ -e "$SANDBOX/pwned" ] && no "no command injection via JSON" || ok "no command injection via JSON"
out=$(sl <<<"{\"model\":{\"display_name\":\"it's \\\"q\\\"\"}}"); has "quotes survive" "$out" "it's \"q\""

# git: detached HEAD + ahead/behind
git -C "$SANDBOX/proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
git clone -q "$SANDBOX/proj" "$SANDBOX/clone" 2>/dev/null
git -C "$SANDBOX/clone" -c user.name=t -c user.email=t@t commit -q --allow-empty -m local
out=$(sl <<<"{\"cwd\":\"$SANDBOX/clone\"}"); has "ahead of upstream" "$out" "⇡1"
git -C "$SANDBOX/clone" reset -q --hard HEAD~2
out=$(sl <<<"{\"cwd\":\"$SANDBOX/clone\"}"); has "behind upstream" "$out" "⇣1"
git -C "$SANDBOX/clone" checkout -q --detach HEAD
sha=$(git -C "$SANDBOX/clone" rev-parse --short=7 HEAD)
out=$(sl <<<"{\"cwd\":\"$SANDBOX/clone\"}"); has "detached HEAD shows sha" "$out" "➦ $sha"
out=$(sl <<<'{"cwd":"/"}'); hasnt "no git segment outside a repo" "$out" $'\ue0a0'
has "dir icon present" "$out" $'\uf07c /'
out=$(sl <<<'{"cost":{"total_duration_ms":60000}}'); has "duration icon present" "$out" $'\uf43a 1m'
out=$(sl <<<"{\"cwd\":\"$SANDBOX/proj\"}"); has "git icon present" "$out" $'\ue0a0 feature/x'

# kubeconfig variations
KUBECONFIG="$SANDBOX/none:$HOME/.kube/config" out=$(KUBECONFIG="$SANDBOX/none:$HOME/.kube/config" sl <<<'{}')
has "KUBECONFIG list, first file missing" "$out" "☸ prod-eu"
printf 'current-context: ""\n' > "$SANDBOX/empty-kube"
out=$(KUBECONFIG="$SANDBOX/empty-kube" sl <<<'{}'); hasnt "empty context hidden" "$out" "☸"

# settings from config.sh
mkdir -p "$HOME/.config/terminal-glow"
printf 'GLOW_SL_K8S=0\nGLOW_SL_COST=0\n' > "$HOME/.config/terminal-glow/config.sh"
out=$(sl <<<"$full"); hasnt "GLOW_SL_K8S=0 hides k8s" "$out" "☸"; hasnt "GLOW_SL_COST=0 hides cost" "$out" "≈\$"
rm -rf "$HOME/.config/terminal-glow"

# comma-decimal locale (de_DE / ka_GE style) must not break the cost
mkdir -p "$SANDBOX/locale"
if command -v localedef >/dev/null && localedef -i ka_GE -f UTF-8 "$SANDBOX/locale/ka_GE.UTF-8" >/dev/null 2>&1; then
  out=$(LOCPATH="$SANDBOX/locale" LC_ALL=ka_GE.UTF-8 "$SL" <<<'{"cost":{"total_cost_usd":2.345}}' 2>&1 | strip)
  has "cost in a comma-decimal locale" "$out" "≈\$2.35"; hasnt "…no printf error" "$out" "invalid"
else
  printf '  %s- skipped comma-locale test (localedef unavailable)%s\n' "$D" "$R"
fi

# speed: it runs on every refresh
start=$(date +%s%N); for _ in 1 2 3 4 5; do "$SL" <<<"$full" >/dev/null; done
ms=$(( ($(date +%s%N) - start) / 5000000 ))
(( ms < 150 )) && ok "fast enough (${ms}ms per render)" || no "too slow: ${ms}ms per render"

# ════════════════════════════════════════════════════════════════════
sec "notifications"
cat > "$SANDBOX/bin/notify-send" <<EOF
#!/bin/sh
printf '%s\n' "\$@" > "$SANDBOX/notified"
EOF
printf '#!/bin/sh\necho "$1" > %s/played\n' "$SANDBOX" > "$SANDBOX/bin/paplay"
chmod +x "$SANDBOX/bin/notify-send" "$SANDBOX/bin/paplay"
notified() { cat "$SANDBOX/notified" 2>/dev/null; }
run_nt() { rm -f "$SANDBOX/notified" "$SANDBOX/played"; "$NT" <<<"$1"; sleep 0.1; }

T="$SANDBOX/transcript.jsonl"
{ echo '{"type":"user","message":{"role":"user","content":"hi"}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Old answer"}]}}'
  echo '{"type":"assistant","isSidechain":true,"message":{"role":"assistant","content":[{"type":"text","text":"subagent text"}]}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Bash"}]}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"\n\n## **Done** — fixed `foo` & <bar>\nsecond line"}]}}'
  echo '{"type":"system","subtype":"x"}'
  echo '{"broken json line'
} > "$T"
run_nt "{\"hook_event_name\":\"Stop\",\"cwd\":\"$SANDBOX/proj\",\"transcript_path\":\"$T\"}"
n=$(notified)
has "Stop → title with project" "$n" "✅ Claude is done · proj"
has "body = first line of last reply, markdown stripped" "$n" "Done — fixed foo &amp; &lt;bar&gt;"
hasnt "…not the second line" "$n" "second line"
has "Stop → normal urgency" "$n" "normal"
[ -f "$SANDBOX/played" ] && ok "sound played" || no "sound played"

run_nt "{\"hook_event_name\":\"Stop\",\"cwd\":\"$HOME\"}"
has "no transcript → default body" "$(notified)" "Your answer is ready"
has "home dir shown as ~" "$(notified)" "· ~"

long=$(printf 'ა%.0s' {1..300})
run_nt "{\"hook_event_name\":\"Stop\",\"cwd\":\"/x\",\"last_assistant_message\":\"$long\"}"
body=$(notified | tail -n1)
eq "long Georgian reply truncated by characters (160)" "${#body}" "160"
iconv -f UTF-8 -t UTF-8 <<<"$body" >/dev/null 2>&1 && ok "…and still valid UTF-8" || no "truncation broke UTF-8"

run_nt '{"hook_event_name":"Notification","cwd":"/x","message":"Claude needs your permission to use Bash"}'
has "permission → critical" "$(notified)" "critical"
has "permission → message" "$(notified)" "needs your permission to use Bash"
run_nt '{"hook_event_name":"Notification","cwd":"/x","message":"Claude is waiting for your input"}'
[ -f "$SANDBOX/notified" ] && no "idle reminder skipped (by text)" || ok "idle reminder skipped (by text)"
run_nt '{"hook_event_name":"Notification","notification_type":"idle_prompt","message":"x"}'
[ -f "$SANDBOX/notified" ] && no "idle reminder skipped (by type)" || ok "idle reminder skipped (by type)"
run_nt '{"hook_event_name":"Notification","cwd":"","transcript_path":"","notification_type":"permission_prompt","message":"p"}'
has "empty fields don't shift the others" "$(notified)" "p"
run_nt '{"hook_event_name":"SubagentStop"}'
[ -f "$SANDBOX/notified" ] && no "unknown events ignored" || ok "unknown events ignored"

mkdir -p "$HOME/.config/terminal-glow"
printf 'GLOW_LANG=ka\nGLOW_SOUND=0\nGLOW_NOTIFY_IDLE=1\n' > "$HOME/.config/terminal-glow/config.sh"
run_nt '{"hook_event_name":"Stop","cwd":"/x/y"}'
has "Georgian title" "$(notified)" "✅ Claude დაასრულა · y"
[ -f "$SANDBOX/played" ] && no "GLOW_SOUND=0 silences" || ok "GLOW_SOUND=0 silences"
run_nt '{"hook_event_name":"Notification","message":"Claude is waiting for your input"}'
has "GLOW_NOTIFY_IDLE=1 lets idle through" "$(notified)" "waiting for your input"
echo 'GLOW_NOTIFY=0' >> "$HOME/.config/terminal-glow/config.sh"
run_nt '{"hook_event_name":"Stop","cwd":"/x"}'
[ -f "$SANDBOX/notified" ] && no "GLOW_NOTIFY=0 disables" || ok "GLOW_NOTIFY=0 disables"
rm -rf "$HOME/.config/terminal-glow"
"$NT" <<<'garbage' && ok "garbage input exits 0" || no "garbage input exits 0"

# Codex: JSON comes as the last argument, not on stdin
rm -f "$SANDBOX/notified"
"$NT" '{"type":"agent-turn-complete","thread-id":"t","turn-id":"1","cwd":"/w/api","input-messages":["fix it"],"last-assistant-message":"**Fixed** the <bug>\nmore"}' </dev/null; sleep 0.1
has "codex: title"            "$(notified)" "✅ Codex is done · api"
has "codex: app name"         "$(notified)" "Codex"
has "codex: first reply line" "$(notified)" "Fixed the &lt;bug&gt;"
hasnt "codex: no second line" "$(notified)" "more"
rm -f "$SANDBOX/notified"
"$NT" '{"type":"agent-turn-complete","cwd":"/w/api"}' </dev/null; sleep 0.1
has "codex: no message → default body" "$(notified)" "Your answer is ready"
rm -f "$SANDBOX/notified"; "$NT" '{"type":"something-else"}' </dev/null
[ -f "$SANDBOX/notified" ] && no "codex: unknown type ignored" || ok "codex: unknown type ignored"
"$NT" 'not json' </dev/null && ok "codex: garbage arg exits 0" || no "codex: garbage arg exits 0"

# ════════════════════════════════════════════════════════════════════
sec "codex config.toml editing"
CP="$REPO/codex/configure.py"
toml_ok() { python3 -c 'import sys,tomllib; tomllib.load(open(sys.argv[1],"rb"))' "$1" 2>/dev/null; }
tq() { python3 -c 'import sys,tomllib,json; d=tomllib.load(open(sys.argv[1],"rb")); print(json.dumps(eval(sys.argv[2],{"d":d})))' "$1" "$2"; }
X="$SANDBOX/codex.toml"
cat > "$X" <<'EOF'
model = "gpt-5.6-sol"
model_reasoning_effort = "high"
[projects."/home/u"]
trust_level = "trusted"

[features]
multi_agent = true

[tui.model_availability_nux]
"gpt-5.6-sol" = 4
EOF
cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null; eq "install exits 0" "$?" "0"
toml_ok "$X" && ok "result is valid TOML" || no "result is valid TOML" "$(cat "$X")"
eq "notify is top-level"         "$(tq "$X" 'd["notify"]')" '["/n.sh"]'
eq "theme"                       "$(tq "$X" 'd["tui"]["theme"]')" '"catppuccin-mocha"'
eq "status line items"           "$(tq "$X" 'd["tui"]["status_line"]')" '["model-with-reasoning", "fast-mode", "current-dir", "git-branch", "context-used", "five-hour-limit", "weekly-limit"]'
eq "terminal title"              "$(tq "$X" 'd["tui"]["terminal_title"]')" '["run-state", "project-name"]'
eq "existing [tui.*] subtable kept" "$(tq "$X" 'd["tui"]["model_availability_nux"]')" '{"gpt-5.6-sol": 4}'
eq "user keys untouched"         "$(tq "$X" '[d["model"], d["features"], d["projects"]]')" '["gpt-5.6-sol", {"multi_agent": true}, {"/home/u": {"trust_level": "trusted"}}]'
python3 "$CP" install "$X" /n.sh >/dev/null; python3 "$CP" install "$X" /n.sh >/dev/null
eq "idempotent (3 installs → 7 marked lines)" "$(grep -c '# terminal-glow$' "$X")" "7"
toml_ok "$X" && ok "still valid after reinstall" || no "invalid after reinstall"
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "uninstall restores byte-for-byte" || no "uninstall differs" "$(diff "$SANDBOX/codex.orig" "$X")"

# user already has [tui] with their own status_line and a notify program
printf 'notify = ["my-notifier"]\nmodel = "m"\n\n[tui]\nstatus_line = ["model-with-reasoning"]\nanimations = false\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
out=$(python3 "$CP" install "$X" /n.sh)
has "reports kept notify"     "$out" "kept your own \`notify\`"
has "reports kept status_line" "$out" "status_line"
eq "user notify kept"         "$(tq "$X" 'd["notify"]')" '["my-notifier"]'
eq "user status_line kept"    "$(tq "$X" 'd["tui"]["status_line"]')" '["model-with-reasoning"]'
eq "theme added into existing [tui]" "$(tq "$X" '[d["tui"]["theme"], d["tui"]["animations"]]')" '["catppuccin-mocha", false]'
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "…uninstall restores it" || no "…uninstall differs" "$(diff "$SANDBOX/codex.orig" "$X")"

# dotted top-level tui.theme, no [tui] table
printf 'tui.theme = "dracula"\n' > "$X"
python3 "$CP" install "$X" /n.sh >/dev/null; rc=$?
toml_ok "$X" && [ $rc -eq 0 ] && ok "dotted tui.theme handled" || no "dotted tui.theme broke the file" "rc=$rc $(cat "$X")"

# user adds a key under the [tui] header we created, then uninstalls
printf 'model = "m"\n' > "$X"
python3 "$CP" install "$X" /n.sh >/dev/null
printf 'animations = false\n' >> "$X"
python3 "$CP" uninstall "$X"
eq "user key under our [tui] survives uninstall" "$(tq "$X" 'd.get("tui")')" '{"animations": false}'

# invalid TOML is never touched
printf 'model = \n[broken\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null 2>&1; eq "invalid TOML → exit 2" "$?" "2"
cmp -s "$X" "$SANDBOX/codex.orig" && ok "invalid TOML untouched" || no "invalid TOML modified"

# no file yet / no trailing newline / symlink
rm -f "$X"; python3 "$CP" install "$X" /n.sh >/dev/null && toml_ok "$X" && ok "creates a missing config.toml" || no "creates a missing config.toml"
python3 "$CP" uninstall "$X"; eq "…and uninstall leaves it empty" "$(cat "$X")" ""
printf 'model = "m"' > "$X"; python3 "$CP" install "$X" /n.sh >/dev/null
toml_ok "$X" && eq "no trailing newline handled" "$(tq "$X" 'd["model"]')" '"m"' || no "no trailing newline broke it"
printf 'model = "m"\n' > "$SANDBOX/real.toml"; ln -sf "$SANDBOX/real.toml" "$X"
python3 "$CP" install "$X" /n.sh >/dev/null
[ -L "$X" ] && grep -q terminal-glow "$SANDBOX/real.toml" && ok "symlinked config.toml stays a symlink" || no "symlink replaced"
rm -f "$X"

# ════════════════════════════════════════════════════════════════════
sec "install → reinstall → uninstall round trip"
printf '# my zshrc\nalias k=kubectl' > "$HOME/.zshrc"            # no trailing newline on purpose
mkdir -p "$HOME/.config" "$HOME/.claude" "$HOME/.claude-work" "$HOME/.claude-broken" "$SANDBOX/dotfiles"
printf 'format = "$all"\n' > "$HOME/.config/starship.toml"
cat > "$HOME/.claude/settings.json" <<'EOF'
{
  "model": "opus",
  "statusLine": {"type": "command", "command": "my-own-statusline.sh"},
  "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "my-stop-hook.sh"}]}],
            "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "guard.sh"}]}]}
}
EOF
echo '{"theme":"dark"}' > "$SANDBOX/dotfiles/work-settings.json"
ln -s "$SANDBOX/dotfiles/work-settings.json" "$HOME/.claude-work/settings.json"
echo '{ "broken": ' > "$HOME/.claude-broken/settings.json"
mkdir -p "$HOME/.codex"
printf 'model = "gpt-5.6-sol"\n[projects."/home/u"]\ntrust_level = "trusted"\n\n[tui.model_availability_nux]\n"gpt-5.6-sol" = 4\n' > "$HOME/.codex/config.toml"
cp "$HOME/.codex/config.toml" "$SANDBOX/codexcfg.orig"
cp "$HOME/.zshrc" "$SANDBOX/zshrc.orig"; cp "$HOME/.config/starship.toml" "$SANDBOX/starship.orig"
cp "$HOME/.claude/settings.json" "$SANDBOX/claude.orig"; cp "$HOME/.claude-broken/settings.json" "$SANDBOX/broken.orig"

inst() { "$REPO/install.sh" --no-packages --no-font --no-gnome "$@" </dev/null 2>&1; }
log=$(inst --lang ka); rc=$?
eq "install exits 0" "$rc" "0"
has "warns about invalid JSON" "$log" "not valid JSON"
cmp -s "$HOME/.claude-broken/settings.json" "$SANDBOX/broken.orig" && ok "invalid settings.json left untouched" || no "invalid settings.json modified"
C="$HOME/.config/terminal-glow/config.sh"
grep -q '^GLOW_LANG=ka' "$C" && ok "language ka written" || no "language ka written"
for k in GLOW_GREETING GLOW_NOTIFY GLOW_SOUND GLOW_NOTIFY_ALWAYS GLOW_NOTIFY_IDLE GLOW_SL_K8S GLOW_SL_COST; do
  grep -q "^$k=" "$C" || no "config has $k"
done; ok "config has all settings"
( . "$C" ) 2>/dev/null && ok "config.sh is valid shell" || no "config.sh is valid shell"
eq "one loader line in .zshrc" "$(grep -c '# terminal-glow$' "$HOME/.zshrc")" "1"
has ".zshrc kept its last line intact" "$(cat "$HOME/.zshrc")" $'alias k=kubectl\n[ -f'
grep -q '# terminal-glow' "$HOME/.config/starship.toml" && ok "starship.toml installed" || no "starship.toml installed"
[ -L "$HOME/.local/bin/terminal-glow" ] && ok "terminal-glow command linked" || no "terminal-glow command linked"
S="$HOME/.claude/settings.json"
has "statusLine → ours" "$(jq -r .statusLine.command "$S")" "terminal-glow/claude/statusline.sh"
eq "user's Stop hook kept + ours added" "$(jq -c '[.hooks.Stop[].hooks[].command | split("/") | last]' "$S")" '["my-stop-hook.sh","notify.sh"]'
eq "unrelated hooks kept" "$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$S")" "guard.sh"
eq "unrelated settings kept" "$(jq -r .model "$S")" "opus"
[ -L "$HOME/.claude-work/settings.json" ] && ok "symlinked settings.json stays a symlink" || no "symlinked settings.json was replaced by a file"
has "…and the dotfile target got updated" "$(cat "$SANDBOX/dotfiles/work-settings.json")" "terminal-glow"

CX="$HOME/.codex/config.toml"
toml_ok "$CX" && ok "codex: config.toml valid after install" || no "codex: config.toml invalid" "$(cat "$CX")"
has "codex: notify → our script" "$(tq "$CX" 'd["notify"][0]')" "terminal-glow/claude/notify.sh"
[ -x "$(tq "$CX" 'd["notify"][0]' | tr -d '"')" ] && ok "codex: notify script is executable" || no "codex: notify script missing"
eq "codex: theme" "$(tq "$CX" 'd["tui"]["theme"]')" '"catppuccin-mocha"'

# reinstall: no --lang, no tty → must keep ka; must not duplicate anything
printf '\nformat = "$directory$character"  # my tweak\n' >> "$HOME/.config/starship.toml"
log=$(inst); rc=$?
eq "reinstall exits 0" "$rc" "0"
grep -q '^GLOW_LANG=ka' "$C" && ok "reinstall keeps language (ka)" || no "reinstall reset the language" "$(grep GLOW_LANG "$C")"
eq "still one loader line" "$(grep -c '# terminal-glow$' "$HOME/.zshrc")" "1"
eq "hooks not duplicated" "$(jq '[.hooks.Stop[].hooks[].command] | length' "$S")" "2"
eq "codex: no duplicates after reinstall" "$(grep -c '# terminal-glow$' "$CX")" "7"
eq "Notification hook once" "$(jq '[.hooks.Notification[].hooks[].command] | length' "$S")" "1"
grep -q 'my tweak' "$HOME/.config/starship.toml" && ok "edited starship.toml preserved" || no "edited starship.toml clobbered"
[ -f "$HOME/.config/terminal-glow/starship.toml.new" ] && ok "new default saved next to it" || no "starship.toml.new missing"
log=$(inst --lang en); grep -q '^GLOW_LANG=en' "$C" && ok "--lang en switches language" || no "--lang en switches language"
"$REPO/install.sh" --lang </dev/null >/dev/null 2>&1; [ $? -ne 0 ] && ok "--lang without value fails cleanly" || no "--lang without value"
"$REPO/install.sh" --lang fr </dev/null >/dev/null 2>&1; [ $? -ne 0 ] && ok "--lang fr rejected" || no "--lang fr rejected"
"$REPO/install.sh" --bogus </dev/null >/dev/null 2>&1; [ $? -ne 0 ] && ok "unknown option rejected" || no "unknown option rejected"

# config.sh from an older version gets the new keys, keeps the user's values
printf 'GLOW_LANG=ka\nGLOW_GREETING=0\n' > "$C"
inst >/dev/null
grep -q '^GLOW_GREETING=0' "$C" && ok "old config: user value kept" || no "old config: user value overwritten"
grep -q '^GLOW_SL_COST=1' "$C" && ok "old config: new keys appended" || no "old config: new keys appended"
eq "old config: no duplicate keys" "$(grep -c '^GLOW_GREETING=' "$C")" "1"

# ── terminal-glow helper ────────────────────────────────────────────
TG="$HOME/.local/bin/terminal-glow"
"$TG" set sound off >/dev/null && grep -q '^GLOW_SOUND=0 *# ' "$C" && ok "tg set sound off (comment kept)" || no "tg set sound off" "$(grep SOUND "$C")"
"$TG" set lang en >/dev/null && grep -qx 'GLOW_LANG=en' "$C" && ok "tg set lang en" || no "tg set lang" "$(grep LANG "$C")"
"$TG" set lang xx >/dev/null 2>&1; [ $? -ne 0 ] && ok "tg rejects bad lang" || no "tg rejects bad lang"
"$TG" set nope on >/dev/null 2>&1; [ $? -ne 0 ] && ok "tg rejects unknown key" || no "tg rejects unknown key"
( . "$C" ) && ok "config.sh still valid shell after edits" || no "config.sh broken by set"
out=$("$TG" preview | strip); has "tg preview renders" "$out" "Opus 5.5"; has "…3 sample lines" "$(wc -l <<<"$out")" "3"
out=$("$TG" doctor 2>&1 | strip); has "tg doctor finds the zshrc hook" "$out" "✓ ~/.zshrc loads terminal-glow"
has "tg doctor checks statusline render" "$out" "✓ status line renders"
has "tg doctor flags broken settings.json" "$out" "is not valid JSON"
has "tg doctor checks codex" "$out" "✓ Codex notifications"
out=$("$TG" help); has "tg help" "$out" "doctor"

# ── glow.zsh in a real interactive zsh ──────────────────────────────
"$TG" set greeting on >/dev/null
out=$(cd "$SANDBOX/proj" && TERM=xterm-256color zsh -i -c '
  print -r "HISTFILE=$HISTFILE"; whence -w claude _glow_claude _glow_kctx; print -r "kctx=$(_glow_kctx)"
  print -r "compdef=$+functions[compdef]"' 2>&1 | strip)
has "zsh: HISTFILE set"        "$out" "HISTFILE=$HOME/.zsh_history"
has "zsh: claude wrapper"      "$out" "claude: function"
has "zsh: compinit loaded"     "$out" "compdef=1"
has "zsh: kube context"        "$out" "kctx=prod-eu"
hasnt "zsh: no greeting when stdout isn't a terminal" "$out" "☸ prod-eu"
hasnt "zsh: no zle noise in non-tty shells" "$out" "can't change option"
if command -v script >/dev/null; then   # run under a pseudo-terminal
  out=$(TERM=xterm-256color script -qec 'zsh -i -c true' /dev/null 2>&1 | strip)
  has "zsh: greeting shown in a terminal" "$out" "☸ prod-eu"
  has "zsh: greeting has the user"        "$out" "$USER"
  hasnt "zsh: no errors in a terminal"    "$out" "error"
fi
hasnt "zsh: no errors on startup" "$out" "error"
hasnt "zsh: no 'not found' on startup" "$out" "not found"
printf "alias claude='echo mine'\n" > "$SANDBOX/pre.zsh"
out=$(zsh -i -c "source $SANDBOX/pre.zsh; source \$HOME/.config/terminal-glow/glow.zsh; whence -w claude" 2>&1 | strip)
has "zsh: user's claude alias wins, no parse error" "$out" "claude: alias"
printf '#!/bin/sh\necho "args:$*"\n' > "$SANDBOX/bin/claude"; chmod +x "$SANDBOX/bin/claude"
out=$(zsh -i -c 'claude --foo "a b"; echo rc=$?' 2>/dev/null | strip | tr -d '\a')
has "zsh: wrapper passes args through" "$out" "args:--foo a b"
has "zsh: wrapper sets tab title" "$out" "]0;🤖 "
"$TG" set greeting off >/dev/null
out=$(TERM=xterm-256color script -qec 'zsh -i -c true' /dev/null 2>&1 | strip); hasnt "greeting can be turned off" "$out" "☸"

# ── uninstall ───────────────────────────────────────────────────────
log=$("$REPO/uninstall.sh" 2>&1); rc=$?
eq "uninstall exits 0" "$rc" "0"
cmp -s "$HOME/.zshrc" "$SANDBOX/zshrc.orig" && ok ".zshrc restored byte-for-byte" || no ".zshrc differs" "$(diff "$SANDBOX/zshrc.orig" "$HOME/.zshrc")"
cmp -s "$HOME/.codex/config.toml" "$SANDBOX/codexcfg.orig" && ok "codex config.toml restored byte-for-byte" || no "codex config differs" "$(diff "$SANDBOX/codexcfg.orig" "$HOME/.codex/config.toml")"
cmp -s "$HOME/.config/starship.toml" "$SANDBOX/starship.orig" && ok "starship.toml restored" || no "starship.toml not restored"
eq "settings.json restored (semantically)" "$(jq -S . "$S")" "$(jq -S . "$SANDBOX/claude.orig")"
[ -L "$HOME/.claude-work/settings.json" ] && ok "symlink still a symlink" || no "symlink replaced"
eq "symlinked settings restored" "$(jq -c . "$SANDBOX/dotfiles/work-settings.json")" '{"theme":"dark"}'
cmp -s "$HOME/.claude-broken/settings.json" "$SANDBOX/broken.orig" && ok "broken settings still untouched" || no "broken settings touched"
[ ! -e "$HOME/.config/terminal-glow" ] && ok "~/.config/terminal-glow removed" || no "~/.config/terminal-glow left behind"
[ ! -e "$HOME/.local/bin/terminal-glow" ] && ok "terminal-glow command removed" || no "terminal-glow command left behind"
log=$("$REPO/uninstall.sh" 2>&1); eq "second uninstall is a no-op" "$?" "0"
"$REPO/uninstall.sh" --nope >/dev/null 2>&1; [ $? -ne 0 ] && ok "uninstall rejects unknown option" || no "uninstall rejects unknown option"

# fresh HOME with nothing at all
rm -rf "$HOME"; mkdir -p "$HOME"
log=$(inst --lang en); eq "install into an empty HOME" "$?" "0"
log=$("$REPO/uninstall.sh" 2>&1); eq "uninstall from it" "$?" "0"
[ ! -e "$HOME/.config/starship.toml" ] && ok "our starship.toml removed (none before)" || no "starship.toml left behind"
eq ".zshrc empty again" "$(cat "$HOME/.zshrc")" ""
if command -v codex >/dev/null; then
  [ ! -e "$HOME/.codex/config.toml" ] && ok "codex config.toml we created is removed" || no "codex config.toml left behind" "$(cat "$HOME/.codex/config.toml")"
fi
log=$(inst --lang en --no-codex); [ ! -e "$HOME/.codex/config.toml" ] && ok "--no-codex skips Codex" || no "--no-codex skips Codex"
"$REPO/uninstall.sh" >/dev/null 2>&1

# ════════════════════════════════════════════════════════════════════
printf '\n%s%d passed%s' "$G" "$pass" "$R"
(( fail > 0 )) && printf ', %s%d failed%s\n' "$Rd" "$fail" "$R" && exit 1
printf '\n'
