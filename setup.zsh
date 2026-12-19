#!/bin/zsh -f
# Run from anywhere. Default to a check, with separate opt-ins for changes.
set -eu
cd "${0:A:h}"
mode=${1:---check}
case "$mode" in
  --check|--install|--tailscale) ;;
  *) print -u2 'Usage: ./setup.zsh [--check|--install|--tailscale]'; exit 2 ;;
esac

if ! (( $+commands[brew] )); then
  print -u2 'Install Homebrew from https://brew.sh/ and follow its PATH instructions first.'
  exit 1
fi

if [[ "$mode" == --tailscale ]]; then
  if [[ ! -d /Applications/Tailscale.app ]]; then
    brew install --cask tailscale-app
  fi
  open -a Tailscale
  print 'Approve the macOS prompts and sign in to your existing tailnet from the menu bar.'
  exit 0
fi

# Respect existing app installations, including manually installed copies.
export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:-}"
if [[ -x "/Applications/ChatGPT.app/Contents/MacOS/ChatGPT" ]]; then
  HOMEBREW_BUNDLE_CASK_SKIP+=" chatgpt"
fi
if [[ -x "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" ]]; then
  HOMEBREW_BUNDLE_CASK_SKIP+=" google-chrome"
fi
slack="/Applications/Slack.app/Contents/MacOS/Slack"
if [[ -x "$slack" ]]; then
  HOMEBREW_BUNDLE_CASK_SKIP+=" slack"
fi
if [[ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]]; then
  HOMEBREW_BUNDLE_CASK_SKIP+=" visual-studio-code"
fi
wispr="/Applications/Wispr Flow.app/Contents/MacOS/Wispr Flow"
if [[ -x "$wispr" ]]; then
  HOMEBREW_BUNDLE_CASK_SKIP+=" wispr-flow"
fi

./keychain-setup.zsh "$mode"
./mercury-setup.zsh "$mode"

rc="$HOME/.zshrc"
if [[ "$mode" == --install ]]; then
  brew bundle install --no-upgrade --file=Brewfile
  if [[ ! -e "$HOME/.oh-my-zsh" ]]; then
    git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
  fi
  if [[ ! -r "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]]; then
    print -u2 'Check the existing ~/.oh-my-zsh directory before continuing.'
    exit 1
  fi
  if [[ ! "$rc" -ef "$PWD/.zshrc" ]]; then
    if [[ -e "$rc" || -L "$rc" ]]; then
      print -u2 'Existing ~/.zshrc left intact. Review it and move it aside as described in README.md.'
      exit 1
    fi
    ln -s "$PWD/.zshrc" "$rc"
  fi
  defaults write -g ApplePressAndHoldEnabled -bool false
fi

brew bundle check --no-upgrade --file=Brewfile
[[ -x "$slack" ]] || { print -u2 'Check Slack in /Applications.'; exit 1; }
[[ -x "$wispr" ]] || { print -u2 'Check Wispr Flow in /Applications.'; exit 1; }
[[ "$rc" -ef "$PWD/.zshrc" ]] || { print -u2 'This checkout is not linked to ~/.zshrc.'; exit 1; }
[[ "$(defaults read -g ApplePressAndHoldEnabled 2>/dev/null)" == 0 ]] ||
  { print -u2 'Hold-to-repeat is not enabled.'; exit 1; }

/bin/zsh -lic '
  (( $+functions[omz] && $+commands[gh] && $+commands[code] &&
     $+commands[gcloud] && $+commands[firebase] &&
     $+functions[_zsh_autosuggest_start] && $+functions[fzf-history-widget] &&
     $+functions[z] && $+functions[_zsh_highlight] )) &&
  [[ ${commands[mercury]-} -ef "$HOME/.local/bin/mercury" ]] &&
  [[ -n ${_comps[brew]-} && -n ${_comps[gh]-} &&
     -n ${fpath[(r)$HOMEBREW_PREFIX/opt/zsh-completions/share/zsh-completions]} ]]
' || { print -u2 'Check the login shell, plugins, completions, code, gcloud, firebase and mercury commands.'; exit 1; }
print 'Brewfile, gcloud, firebase, Slack, Wispr Flow, Zsh, completions and hold-to-repeat verified.'
