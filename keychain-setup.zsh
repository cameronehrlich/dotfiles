#!/bin/zsh -f
# Install only the signed app payload. Never execute package install scripts.
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
version=2.0.0
digest=f51de6d2ed03157bcc872ef139d33f51c491ee08a8d6c6427a6a6c6d867fd318
requirement='anchor apple generic and identifier "com.otherlandlabs.icloud-keychain" and certificate leaf[subject.OU] = "RE4JN752MW"'
app="$HOME/.local/lib/icloud-keychain-$version.app"
exe="$app/Contents/MacOS/icloud-keychain"
bin="$HOME/.local/bin"
repo="${0:A:h}"
mode=${1:---check}
[[ $mode == --check || $mode == --install ]] || exit 2

verify_app() {
  codesign --verify --deep --strict -R="$requirement" "$1"
  spctl --assess --type execute "$1"
}

if [[ $mode == --install && ! -e $app ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  file="icloud-keychain-$version-macos-universal.pkg"
  curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 \
    "https://github.com/piotrrojek/icloud-keychain/releases/download/v$version/$file" -o "$tmp/release.pkg"
  (cd "$tmp" && echo "$digest  release.pkg" | shasum -a 256 -c -)
  pkgutil --check-signature "$tmp/release.pkg" >/dev/null
  pkgutil --expand-full "$tmp/release.pkg" "$tmp/extracted"
  payload="$tmp/extracted/Payload/usr/local/lib/icloud-keychain.app"
  verify_app "$payload"
  mkdir -p "$HOME/.local/lib"
  mv -n "$payload" "$app"
fi
[[ -x $exe ]] || { print -u2 'Run ./keychain-setup.zsh --install first.'; exit 1; }
verify_app "$app"
[[ "$("$exe" --version)" == *"$version"* ]] || exit 1
link_tool() {
  if [[ ! "$2" -ef "$1" ]]; then
    if [[ $mode != --install || -e "$2" || -L "$2" ]]; then
      print -u2 "Check the link at $2"
      exit 1
    fi
    ln -s "$1" "$2"
  fi
}
if [[ $mode == --install ]]; then mkdir -p "$bin"; fi
link_tool "$exe" "$bin/icloud-keychain"
link_tool "$repo/bin/with-api-key" "$bin/with-api-key"
print "Verified icloud-keychain $version and with-api-key."
