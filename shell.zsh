# Source once, after Oh My Zsh and any local configuration.
alias be='bundle exec'
if (( $+commands[brew] )); then
  () {
    local prefix="${HOMEBREW_PREFIX:-$(brew --prefix)}"
    local suggestions="$prefix/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
    local highlighting="$prefix/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
    [[ -r "$suggestions" ]] && source "$suggestions"
    if (( $+commands[fzf] )); then
      source <(fzf --zsh)
    fi
    if (( $+commands[zoxide] )); then
      eval "$(zoxide init zsh)"
    fi
    [[ -r "$highlighting" ]] && source "$highlighting"
  }
fi
