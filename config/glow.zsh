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
  # key bindings need the line editor; skip them in `zsh -i -c` (e.g. Claude Code's shell snapshot)
  if [[ ! -o zle || ! -t 0 ]]; then
    :
  elif _fzf_init=$(fzf --zsh 2>/dev/null) && [[ -n $_fzf_init ]]; then
    eval "$_fzf_init"
  else
    for _f in /usr/share/doc/fzf/examples/key-bindings.zsh /usr/share/doc/fzf/examples/completion.zsh; do
      [[ -f $_f ]] && source $_f
    done
  fi
  unset _f _fzf_init
fi

# ── zoxide: `z name` jumps to a frequently used dir ─────────────────
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

# ── history ─────────────────────────────────────────────────────────
HISTFILE=${HISTFILE:-$HOME/.zsh_history}   # zsh saves nothing without it
HISTSIZE=100000; SAVEHIST=100000
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS SHARE_HISTORY EXTENDED_HISTORY

# ── completion (oh-my-zsh already runs compinit) ────────────────────
if ! (( $+functions[compdef] )); then
  autoload -Uz compinit && compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zcompdump-$ZSH_VERSION"
fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'          # case-insensitive
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*:descriptions' format '%F{#cba6f7}── %d ──%f'

# ── keys: Ctrl+←/→ word jump, Home/End, Delete ──────────────────────
bindkey '^[[1;5C' forward-word;       bindkey '^[[1;5D' backward-word
bindkey '^[[H'    beginning-of-line;  bindkey '^[[F'    end-of-line
bindkey '^[OH'    beginning-of-line;  bindkey '^[OF'    end-of-line
bindkey '^[[3~'   delete-char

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
function _glow_claude {
  local label=$1; shift
  local name=${PWD:t}; [[ $PWD == $HOME ]] && name="~"
  print -rn -- $'\e]0;'"🤖 ${name}${label:+ · $label}"$'\a'
  CLAUDE_CODE_DISABLE_TERMINAL_TITLE=1 command claude "$@"
  local rc=$?
  print -rn -- $'\e]0;'"${PWD/#$HOME/~}"$'\a'
  return $rc
}
# (an existing `alias claude=…` of yours wins — use _glow_claude in it if you like)
(( $+aliases[claude] )) || function claude { _glow_claude "" "$@" }

# ── current kube context, read straight from kubeconfig (kubectl is slow) ─
function _glow_kctx {
  local f
  for f in ${(s.:.)${KUBECONFIG:-$HOME/.kube/config}}; do
    [[ -f $f ]] || continue
    f=$(sed -n 's/^current-context:[[:space:]]*//p' $f 2>/dev/null | head -n1 | tr -d "\"'\r")
    [[ -n $f ]] && { print -r -- $f; return }
  done
}

# ── prompt ──────────────────────────────────────────────────────────
(( $+commands[starship] )) && eval "$(starship init zsh)"

# ── one-line greeting (disable: GLOW_GREETING=0 in config.sh) ───────
if [[ -o interactive && -t 1 && "${GLOW_GREETING:-1}" == 1 && -z "$TMUX" && "$TERM_PROGRAM" != "vscode" ]]; then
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
    local line="%F{#cba6f7}${g}, %B${USER//\%/%%}%b%f  %F{#6c7086}·%f  %F{#89b4fa}$(date '+%H:%M')%f"
    k8s=$(_glow_kctx)
    [[ -n $k8s ]] && line+="  %F{#6c7086}·%f  %F{#74c7ec}☸ ${k8s}%f"
    print -P "$line"
  }
fi
