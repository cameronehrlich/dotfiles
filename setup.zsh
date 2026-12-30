#!/bin/zsh -f
# Run from anywhere. Default to a check, with separate opt-ins for changes.
set -eu
here=${0:A:h}
mode=${1:---check}
case "$mode" in
  --check|--install|--tailscale) ;;
  --workspaces|--check-workspaces)
    shift
    if [[ $mode == --workspaces ]]; then action=--install; else action=--check; fi
    exec /bin/zsh -f "$here/workspaces-setup.zsh" "$action" "$@"
    ;;
  *) print -u2 'Usage: ./setup.zsh [--check|--install|--tailscale|--workspaces|--check-workspaces]'; exit 2 ;;
esac
cd "$here"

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
antigravity="/Applications/Antigravity.app/Contents/MacOS/Antigravity"
[[ ! -x "$antigravity" ]] || HOMEBREW_BUNDLE_CASK_SKIP+=" antigravity"
claude="/Applications/Claude.app/Contents/MacOS/Claude"
orbstack="/Applications/OrbStack.app/Contents/MacOS/OrbStack"
[[ ! -x "$claude" ]] || HOMEBREW_BUNDLE_CASK_SKIP+=" claude"
[[ ! -x "$orbstack" ]] || HOMEBREW_BUNDLE_CASK_SKIP+=" orbstack"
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
fi

/bin/zsh -f ./cloudflare-setup.zsh "$mode"
/bin/zsh -f ./graphify-setup.zsh "$mode"
/bin/zsh -f ./karabiner-setup.zsh "$mode"
/bin/zsh -f ./macos.zsh "$mode"
brew bundle check --no-upgrade --file=Brewfile
[[ -x "$antigravity" ]] || { print -u2 'Check Antigravity in /Applications.'; exit 1; }
[[ -d /Applications/Amphetamine.app ]] || { print -u2 'Check Amphetamine in the Mac App Store.'; exit 1; }
[[ -x "$claude" ]] || { print -u2 'Check Claude in /Applications.'; exit 1; }
[[ -x "$orbstack" ]] || { print -u2 'Check OrbStack in /Applications.'; exit 1; }
[[ -x "$slack" ]] || { print -u2 'Check Slack in /Applications.'; exit 1; }
[[ -x "$wispr" ]] || { print -u2 'Check Wispr Flow in /Applications.'; exit 1; }
[[ "$rc" -ef "$PWD/.zshrc" ]] || { print -u2 'This checkout is not linked to ~/.zshrc.'; exit 1; }

/bin/zsh -lic '
  (( $+functions[omz] && $+commands[gh] && $+commands[code] &&
     $+commands[uv] && $+commands[graphify] && $+commands[gog] && $+commands[rg] &&
     $+commands[gcloud] && $+commands[firebase] && $+commands[cf] &&
     $+functions[_zsh_autosuggest_start] && $+functions[fzf-history-widget] &&
     $+functions[z] && $+functions[_zsh_highlight] )) &&
  [[ ${commands[mercury]-} -ef "$HOME/.local/bin/mercury" ]] &&
  [[ ${commands[cf]-} -ef "$HOMEBREW_PREFIX/bin/cf" ]] &&
  [[ ! -x "$HOME/.local/bin/gog" || ${commands[gog]-} -ef "$HOME/.local/bin/gog" ]] &&
  [[ -n ${_comps[brew]-} && -n ${_comps[gh]-} &&
     -n ${fpath[(r)$HOMEBREW_PREFIX/opt/zsh-completions/share/zsh-completions]} ]]
' || { print -u2 'Check the login shell, plugins, completions and CLI paths including cf and ~/.local/bin/gog.'; exit 1; }
print 'Brewfile, desktop apps, CLI tools, Zsh, completions and macOS preferences verified.'
if [[ $mode == --install ]]; then
  print 'Run ./setup.zsh --workspaces for Project Workspaces and its Codex skill.'
fi
