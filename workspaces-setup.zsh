#!/bin/zsh -f
# Post-authentication setup. Keep the private skill sources out of dotfiles.
set -eu
set -o pipefail
umask 077
mode=${1:---check}
source_dir=${2:-}
if (( $# > 2 )) || [[ $mode != --install && $mode != --check ]]; then
  print -u2 'Usage: workspaces-setup.zsh [--install|--check] [reviewed-skills-directory]'
  exit 2
fi

fail() { print -u2 -- "$1"; exit 1; }
pin=a630fb187983f07352341b8767ab3a4bd6e120db
companion_sha=0fc20fcdd25267ddb39674689f08ae714fffa85e9b838f9d940950687554d2c0
repo=ssh://git@github.com/cameronehrlich/project-workspaces.git
export UV_PYTHON_DOWNLOADS=never GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND='ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o ForwardAgent=no'
export PATH="$HOME/.local/bin:$PATH"
(( $+commands[uv] )) || fail 'Install uv first.'
if [[ $mode == --check ]]; then export UV_OFFLINE=1; fi
bin=$(uv tool dir --bin)/project
tool=$(uv tool dir)/project-workspaces
skills=${CODEX_HOME:-$HOME/.codex}/skills
[[ ! -L $skills ]] || fail "Review the existing skills symlink."

# Never replace an unrelated executable, environment or local edits.
if (( $+commands[project] )) && [[ ! ${commands[project]} -ef $bin ]]; then
  fail 'Another project command is on PATH.'
fi
if [[ -e $bin || -L $bin || -e $tool || -L $tool ]]; then
  [[ ! -L $tool && -x $bin && $bin -ef $tool/bin/project && -f $tool/uv-receipt.toml ]] ||
    fail 'Review the existing project executable or uv tool.'
  grep -Fq "$repo" "$tool/uv-receipt.toml" ||
    fail 'The installed tool uses another source.'
fi

names=(project-workspaces)
if [[ -n $source_dir ]]; then
  [[ -d $source_dir && ! -L $source_dir ]] || fail 'Check the reviewed skill directory.'
  names+=(catchup distill)
fi

# Work offline for checks. During installation read the companion at the CLI pin.
companion=$skills/project-workspaces
if [[ $mode == --install ]]; then
  scratch=$(mktemp -d)
  trap 'rm -rf -- "$scratch"' EXIT
  git init -q "$scratch"
  git -C "$scratch" fetch -q --depth=1 --no-tags "$repo" "$pin"
  git -C "$scratch" archive "$pin" skills/project-workspaces | tar -xf - -C "$scratch"
  companion=$scratch/skills/project-workspaces
fi

for name in $names; do
  dest=$skills/$name
  [[ ! -L $dest && ! -L $dest/agents ]] || fail "Review symlinks in $dest."
  src=$source_dir/$name
  if [[ $name == project-workspaces ]]; then src=$companion; fi
  [[ ! -L $src && ! -L $src/agents ]] || fail "Review the source for $name."
  for file in SKILL.md agents/openai.yaml; do
    [[ -s $src/$file && -f $src/$file && ! -L $src/$file ]] || fail "Missing or unsafe $name/$file."
    if [[ $mode == --check || -e $dest ]]; then
      [[ -f $dest/$file && ! -L $dest/$file ]] && cmp -s "$src/$file" "$dest/$file" ||
        fail "Review local differences in $name before replacing it."
    fi
  done
done
digest=$(cat "$companion/SKILL.md" "$companion/agents/openai.yaml" | shasum -a 256)
[[ ${digest%% *} == $companion_sha ]] || fail 'Workspace skill differs from the pinned version.'

if [[ $mode == --install ]]; then
  uv tool install --no-python-downloads "git+$repo@$pin"
  for name in $names; do
    dest=$skills/$name
    [[ ! -e $dest && ! -L $dest ]] || continue
    src=$source_dir/$name
    if [[ $name == project-workspaces ]]; then src=$companion; fi
    mkdir -p "$skills"
    mkdir "$dest"
    mkdir "$dest/agents"
    cp "$src/SKILL.md" "$dest/"
    cp "$src/agents/openai.yaml" "$dest/agents/"
  done
fi

[[ -x $bin && $bin -ef $tool/bin/project ]] && grep -Fq "$pin" "$tool/uv-receipt.toml" ||
  fail 'Check the installed revision of project-workspaces.'
"$bin" --version
"$bin" spec >/dev/null
print "Verified project and Codex skills (${(j:, :)names})."
