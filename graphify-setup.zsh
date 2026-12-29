#!/bin/zsh -f
# Install the Graphify CLI in an isolated uv environment. Leave existing tools alone.
set -eu
mode=${1:---check}
path=("$HOME/.local/bin" $path)
case "$mode" in
  --check|--install) ;;
  *) print -u2 'Usage: ./graphify-setup.zsh [--check|--install]'; exit 2 ;;
esac

if [[ $mode == --install ]] && ! (( $+commands[graphify] )); then
  uv tool install --no-progress --python 3.14 'graphifyy==0.9.18'
  rehash
fi
if ! (( $+commands[graphify] )); then
  print -u2 'Graphify unavailable. Check ~/.local/bin on PATH and run ./graphify-setup.zsh --install.'
  exit 1
fi
version=$(graphify --version)
[[ $version == 'graphify '* ]] || { print -u2 'Unexpected graphify command on PATH.'; exit 1; }
print -r -- "$version"
