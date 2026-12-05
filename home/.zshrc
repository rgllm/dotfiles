# Plain zsh: no framework. Homebrew comes from .zprofile.
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in *":$PNPM_HOME:"*) ;; *) export PATH="$PNPM_HOME:$PATH" ;; esac
export EDITOR=nvim
export MANPAGER="sh -c 'col -bx | bat -l man -p'"

# History
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000
setopt EXTENDED_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE SHARE_HISTORY
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS EXTENDED_GLOB NO_CASE_GLOB INTERACTIVE_COMMENTS CORRECT

# Completion: rebuild the dump at most once a day
fpath=("$HOME/.zfunc" "$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)
autoload -Uz compinit
_zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
mkdir -p "${_zcompdump%/*}"
if [[ -n $_zcompdump(#qN.mh-24) ]]; then compinit -C -d "$_zcompdump"; else compinit -d "$_zcompdump"; fi
unset _zcompdump
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# Keys: Up/Down search history by the typed prefix
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey -e
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search

# Tools
eval "$(mise activate zsh)"
eval "$(starship init zsh)"
eval "$(direnv hook zsh)"
eval "$(zoxide init zsh)"
source <(fzf --zsh)
source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"

# Aliases
alias cd='z'
alias cat='bat'
alias ls='eza -lah --group-directories-first --icons=auto'
alias lsa='ls -a'
alias vim='nvim'
alias code='codium'
alias p='pnpm'
alias ga='git add .'
alias gaa='git add -A'
alias gc='git commit -m'
alias gp='git push'
alias gl='git pull --rebase'
alias gco='git checkout'
alias gs='git status -sb'
alias glg='git log --oneline --graph --decorate --all'
alias gclean='git reset --hard HEAD && git clean -fd'
alias d='docker'
alias dc='docker compose'
alias rebuild='sudo darwin-rebuild switch --flake ~/.dotfiles#mac'
alias flushdns='sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder'

# Functions
mkcd() { mkdir -p "$1" && cd "$1"; }
serve() { python3 -m http.server "${1:-8000}"; }
jqf() { jq -C . | less -R; }
ips() { ipconfig getifaddr en0 || ipconfig getifaddr en1 || echo "no ip"; }
ports() { lsof -nP -iTCP -sTCP:LISTEN; }
ql() { qlmanage -p "$@" >/dev/null 2>&1 & }
cdf() { cd "$(fd -t d . "${1:-.}" | fzf)" || return 1; }

# clone <owner/repo | repo>: clone into ~/dev/<owner>/<repo> (owner defaults to rgllm) and cd into it
clone() {
  local repo="$1"
  [[ $repo == */* ]] || repo="rgllm/$repo"
  local dest="$HOME/dev/$repo"
  if [ ! -d "$dest" ]; then
    gh repo clone "$repo" "$dest" || return 1
    git -C "$dest" maintenance register --config-file "$HOME/.gitconfig.local"
  fi
  cd "$dest"
}

# Bitwarden session for direnv's `use bitwarden` (kept in the login keychain)
bw-unlock() {
  local session
  session="$(bw unlock --raw)" || return 1
  security add-generic-password -U -a "$USER" -s bw-session -w "$session"
  BW_SESSION="$session" bw sync >/dev/null && echo "Bitwarden unlocked for direnv."
}
bw-lock() { security delete-generic-password -a "$USER" -s bw-session >/dev/null 2>&1; bw lock >/dev/null; }

# SSH to the Air with a dark red Ghostty background, restored on exit (incl. Ctrl-C)
ssh() {
  [[ $1 == air ]] || { command ssh "$@"; return; }
  printf '\e]11;#3a0f12\a\e]2;🛰 air\a'
  { command ssh "$@" } always { printf '\e]111\a' }
}
air() { ssh air "$@"; }

# Machine-specific settings and secrets (not in the repo)
[ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"

# Must be last
source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
