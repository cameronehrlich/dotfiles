# Interactive shells use macOS Zsh. Let Oh My Zsh run compinit once.
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv zsh)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv zsh)"
fi
typeset -U path PATH fpath FPATH
[[ ! -d "$HOME/.local/bin" ]] || path=("$HOME/.local/bin" $path)
if [[ -n ${HOMEBREW_PREFIX:-} ]]; then
  fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" "$HOMEBREW_PREFIX/opt/zsh-completions/share/zsh-completions" $fpath)
fi

export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
plugins=()
source "$ZSH/oh-my-zsh.sh"
setopt NO_BEEP

# Local preferences stay outside the repository.
[[ ! -r "$HOME/.zshrc.local" ]] || source "$HOME/.zshrc.local"

if (( $+commands[fzf] )); then
  source <(fzf --zsh)
fi
if (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
fi
if [[ -n ${HOMEBREW_PREFIX:-} ]]; then
  source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  # Load last so all widgets are highlighted.
  source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
