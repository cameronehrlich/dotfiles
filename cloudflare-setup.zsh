#!/bin/zsh -f
# Install the official CLI independently of project-specific Wrangler versions.
set -eu
mode=${1:---check}
case "$mode" in
  --check|--install) ;;
  *) print -u2 'Usage: zsh -f cloudflare-setup.zsh [--check|--install]'; exit 2 ;;
esac

prefix=$(brew --prefix)
export PATH="$prefix/bin:$PATH"
pkg="$prefix/lib/node_modules/cf"
target=1.2.0
version=''
if [[ -e "$pkg" ]]; then
  version=$("$prefix/bin/node" -e '
    const pkg = require(process.argv[1])
    if (pkg.name !== "cf" || pkg.repository?.url !== "https://github.com/cloudflare/cf.git") {
      console.error("Unexpected cf package. Review before installing.")
      process.exit(1)
    }
    console.log(pkg.version)
  ' "$pkg/package.json")
fi

for name in cf cloudflare; do
  file="$prefix/bin/$name"
  if [[ -e "$file" || -L "$file" ]] && [[ ! "$file" -ef "$pkg/bin/cf" ]]; then
    print -u2 "Existing $file left intact. Resolve this command conflict first."
    exit 1
  fi
done

autoload -Uz is-at-least
if [[ ! "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || ! is-at-least "$target" "$version" || [[ ! -x "$prefix/bin/cf" ]]; then
  if [[ "$mode" == --check ]]; then
    print -u2 "Install stable Cloudflare CLI $target or later."
    exit 1
  fi
  "$prefix/bin/npm" install --global --prefix "$prefix" --registry=https://registry.npmjs.org --no-audit --no-fund "cf@$target"
  version=$target
fi
[[ "$("$prefix/bin/cf" --version)" == "$version" ]] || { print -u2 'Unexpected cf version.'; exit 1; }
print "Verified Cloudflare CLI $version."
