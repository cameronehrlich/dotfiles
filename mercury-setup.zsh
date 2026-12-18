#!/bin/zsh -f
# Install the official Mercury banking CLI without running a remote script.
set -eu
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
mode=${1:---check}
[[ $mode == --install || $mode == --check ]] || exit 2
version=0.13.2
bin="$HOME/.local/bin"
exe="$bin/mercury"

if [[ $mode == --install && ! -e $exe && ! -L $exe ]]; then
  case "$(uname -m)" in
    arm64) arch=arm64; digest=44fb77a187ab751362cfe9cf2647f6bf6b20b304df4fb8a8cf3286eb3d034052 ;;
    x86_64) arch=amd64; digest=a08ed12508213287683912d74bc20fe59a10cdbf364c81a7684f3094290e09b9 ;;
    *) print -u2 'Unsupported Mac architecture.'; exit 1 ;;
  esac
  mkdir -p "$bin"
  tmp=$(mktemp -d "$bin/.mercury.XXXXXXXX")
  trap 'rm -rf -- "$tmp"' EXIT
  archive="mercury_${version}_macos_${arch}.zip"
  curl -q --proto '=https' --proto-redir '=https' -fsSL --retry 2 \
    "https://cli.mercury.com/v$version/$archive" -o "$tmp/$archive"
  (cd "$tmp" && print -r -- "$digest  $archive" | shasum -a 256 -c -)
  unzip -p "$tmp/$archive" mercury > "$tmp/mercury"
  chmod 755 "$tmp/mercury"
  [[ "$(MERCURY_NO_UPDATE_CHECK=1 "$tmp/mercury" --version)" == "mercury version $version" ]]
  mv -n "$tmp/mercury" "$exe"
fi

[[ -f $exe && -x $exe ]] || { print -u2 'Check ~/.local/bin/mercury or run ./mercury-setup.zsh --install.'; exit 1; }
installed=$(MERCURY_NO_UPDATE_CHECK=1 "$exe" --version)
[[ $installed == 'mercury version '* ]] || { print -u2 'Unexpected Mercury CLI version output.'; exit 1; }
print -r -- "Verified $installed."
