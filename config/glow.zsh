# ═════════════════════════ ✨ terminal-glow ═════════════════════════
# Sourced from ~/.zshrc. Settings live in ~/.config/terminal-glow/config.sh
[ -f "$HOME/.config/terminal-glow/config.sh" ] && source "$HOME/.config/terminal-glow/config.sh"
export PATH="$HOME/.local/bin:$PATH"

# ── oh-my-zsh extras (only if oh-my-zsh is present) ─────────────────
if (( $+functions[omz] )) && [[ -d "$ZSH/plugins" ]]; then
  for _p in sudo extract colored-man-pages kubectl; do
    [[ -f "$ZSH/plugins/$_p/$_p.plugin.zsh" ]] && source "$ZSH/plugins/$_p/$_p.plugin.zsh"
  done
  unset _p
fi

# ── modern replacements (each only if installed) ────────────────────
if (( $+commands[eza] )); then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='eza -lh --icons=auto --group-directories-first --git'
  alias la='eza -lah --icons=auto --group-directories-first --git'
  alias lt='eza --tree --level=2 --icons=auto'
fi
if (( $+commands[bat] )); then
  alias cat='bat --paging=never --style=plain'
  export BAT_THEME="${BAT_THEME:-TwoDark}"
fi
(( $+commands[btop] )) && alias top='btop'
(( $+commands[fastfetch] )) && alias ff='fastfetch'
alias please='sudo $(fc -ln -1)'

# ── fzf: Ctrl+R history · Ctrl+T files · Alt+C cd ───────────────────
if (( $+commands[fzf] )); then
  (( $+commands[fd] )) && export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git' \
                       && export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_DEFAULT_OPTS="--height 50% --layout=reverse --border=rounded \
 --color=bg+:#313244,spinner:#f5e0dc,hl:#f38ba8,fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc \
 --color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8,border:#89b4fa"
  (( $+commands[bat] )) && export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
  for _f in /usr/share/doc/fzf/examples/key-bindings.zsh /usr/share/doc/fzf/examples/completion.zsh; do
    [[ -f $_f ]] && source $_f
  done
  unset _f
fi

# ── zoxide: `z name` jumps to a frequently used dir ─────────────────
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

# ── history ─────────────────────────────────────────────────────────
HISTSIZE=100000; SAVEHIST=100000
setopt HIST_IGNORE_ALL_DUPS SHARE_HISTORY

# ── autosuggestions / syntax highlighting (if not loaded already) ───
if ! (( $+functions[_zsh_autosuggest_start] )); then
  [[ -f /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]] && \
    source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
if [[ -z "$ZSH_HIGHLIGHT_VERSION" ]]; then
  [[ -f /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] && \
    source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi

# ── Claude Code: tab title = 🤖 project ─────────────────────────────
# Usage from your own wrappers:  _glow_claude <label> "$@"
_glow_claude() {
  local label=$1; shift
  local name=${PWD:t}; [[ $PWD == $HOME ]] && name="~"
  print -n "\e]0;🤖 ${name}${label:+ · $label}\a"
  CLAUDE_CODE_DISABLE_TERMINAL_TITLE=1 command claude "$@"
  local rc=$?
  print -n "\e]0;${PWD/#$HOME/~}\a"
  return $rc
}
claude() { _glow_claude "" "$@" }

# ── prompt ──────────────────────────────────────────────────────────
(( $+commands[starship] )) && eval "$(starship init zsh)"

# ── one-line greeting (disable: GLOW_GREETING=0 in config.sh) ───────
if [[ -o interactive && "${GLOW_GREETING:-1}" == 1 && -z "$TMUX" && "$TERM_PROGRAM" != "vscode" ]]; then
  () {
    local h=$(date +%H) g k8s
    if [[ "$GLOW_LANG" == ka ]]; then
      if   (( h < 12 )); then g="☀️  დილა მშვიდობისა"
      elif (( h < 18 )); then g="🌤️  გამარჯობა"
      else                    g="🌙 საღამო მშვიდობისა"; fi
    else
      if   (( h < 12 )); then g="☀️  Good morning"
      elif (( h < 18 )); then g="🌤️  Good afternoon"
      else                    g="🌙 Good evening"; fi
    fi
    local line="%F{#cba6f7}${g}, %B${USER}%b%f  %F{#6c7086}·%f  %F{#89b4fa}$(date '+%H:%M')%f"
    (( $+commands[kubectl] )) && k8s=$(kubectl config current-context 2>/dev/null)
    [[ -n $k8s ]] && line+="  %F{#6c7086}·%f  %F{#74c7ec}☸ ${k8s}%f"
    print -P "$line"
  }
fi
