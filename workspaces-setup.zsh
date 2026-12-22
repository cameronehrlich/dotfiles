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
pin=a26bd33340256bc42a374392bda5029280e3f367
companion_sha=971eb864231a21fc786caaaa3f10ab94181abf117d585b28fa439c55488c3d55
previous_pin=a630fb187983f07352341b8767ab3a4bd6e120db
previous_sha=ae54cc1f17fbeb454125cde11d5143d0d798cafdfd2ce1f98ced461ffe9a11b0
repo=ssh://git@github.com/cameronehrlich/project-workspaces.git
export UV_PYTHON_DOWNLOADS=never GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND='ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o ForwardAgent=no'
export PATH="$HOME/.local/bin:$PATH"
(( $+commands[uv] )) || fail 'Install uv first.'
if [[ $mode == --check ]]; then export UV_OFFLINE=1; fi
bin=$(uv tool dir --bin)/project
tool=$(uv tool dir)/project-workspaces
skills=${CODEX_HOME:-$HOME/.codex}/skills
dest=$skills/project-workspaces
[[ ! -L $skills ]] || fail 'Review the existing skills symlink.'

# Include both filenames and file boundaries. Stop on extra files, even hidden ones.
skill_digest() {
  local dir=$1 result file
  local -a entries
  [[ -d $dir && ! -L $dir && -d $dir/agents && ! -L $dir/agents ]] || return 1
  entries=("$dir"/*(DN) "$dir"/agents/*(DN))
  (( ${#entries} == 3 )) || return 1
  for file in SKILL.md agents/openai.yaml; do
    [[ -s $dir/$file && -f $dir/$file && ! -L $dir/$file ]] || return 1
  done
  result=$(cd "$dir" && shasum -a 256 SKILL.md agents/openai.yaml | shasum -a 256) || return 1
  print -r -- "${result%% *}"
}

installed_at() {
  [[ ! -L $tool && -x $bin && $bin -ef $tool/bin/project &&
     ! -L $tool/uv-receipt.toml && -f $tool/uv-receipt.toml ]] &&
    grep -Fq "$repo?rev=$1\"" "$tool/uv-receipt.toml"
}

# Check every destination before changing anything. Allow a retry after a partial upgrade.
if (( $+commands[project] )) && [[ ! ${commands[project]} -ef $bin ]]; then
  fail 'Another project command is on PATH.'
fi
if [[ -e $bin || -L $bin || -e $tool || -L $tool ]]; then
  installed_at "$pin" || installed_at "$previous_pin" || fail 'Review the existing CLI source or revision.'
fi
current=missing
if [[ -e $dest || -L $dest ]]; then
  current=$(skill_digest "$dest") || fail 'Review the local workspace skill structure.'
  [[ $current == $companion_sha || $current == $previous_sha ]] ||
    fail 'Review local changes in project-workspaces before upgrading.'
fi

# Other skills have independent owners and no automatic upgrade path here.
names=()
if [[ -n $source_dir ]]; then
  [[ -d $source_dir && ! -L $source_dir ]] || fail 'Check the reviewed skill directory.'
  names=(catchup distill)
fi
for name in $names; do
  src=$source_dir/$name
  target=$skills/$name
  for dir in "$src" "$target"; do
    [[ ! -L $dir && ! -L $dir/agents ]] || fail "Review symlinks in $name."
  done
  for file in SKILL.md agents/openai.yaml; do
    [[ -s $src/$file && -f $src/$file && ! -L $src/$file ]] || fail "Missing or unsafe $name/$file."
    if [[ $mode == --check || -e $target ]]; then
      [[ -f $target/$file && ! -L $target/$file ]] && cmp -s "$src/$file" "$target/$file" ||
        fail "Review local differences in $name before replacing it."
    fi
  done
done

if [[ $mode == --install ]]; then
  stage=$skills/.workspace-update
  [[ ! -e $stage && ! -L $stage ]] || fail "Review the interrupted update in $stage."
  if [[ $current != $companion_sha ]]; then
    scratch=$(mktemp -d)
    trap 'rm -r -- "$scratch"' EXIT
    git init -q "$scratch"
    git -C "$scratch" fetch -q --depth=1 --no-tags "$repo" "$pin"
    git -C "$scratch" archive "$pin" skills/project-workspaces | tar -xf - -C "$scratch"
    companion=$scratch/skills/project-workspaces
    [[ $(skill_digest "$companion") == $companion_sha ]] || fail 'Check the reviewed skill digest.'
  fi
  if ! installed_at "$pin"; then
    uv tool install --no-python-downloads --reinstall "git+$repo@$pin"
  fi
  installed_at "$pin" || fail 'Check the new CLI before installing skills.'
  "$bin" spec >/dev/null
  mkdir -p "$skills"
  if [[ $current != $companion_sha ]]; then
    # A stable, exclusive staging path also makes an interrupted switch discoverable.
    mkdir "$stage" || fail "Review the existing update in $stage."
    cp -R "$companion" "$stage/new"
    [[ $(skill_digest "$stage/new") == $companion_sha ]] || fail "Check staged files in $stage."
    if [[ $current == $previous_sha ]]; then
      if [[ $(skill_digest "$dest") != $previous_sha ]]; then
        rm "$stage/new/SKILL.md" "$stage/new/agents/openai.yaml"
        rmdir "$stage/new/agents" "$stage/new" "$stage"
        fail 'Preserved local changes made during the upgrade.'
      fi
      mv "$dest" "$stage/previous"
    fi
    if [[ -e $dest || -L $dest ]] || ! mv "$stage/new" "$dest"; then
      if [[ ! -e $dest && ! -L $dest && -d $stage/previous ]]; then
        mv "$stage/previous" "$dest"
      fi
      fail "Check the interrupted skill update in $stage."
    fi
    [[ $(skill_digest "$dest") == $companion_sha ]] || fail "Check the installed skill and $stage."
    if [[ $current == $previous_sha ]]; then
      [[ $(skill_digest "$stage/previous") == $previous_sha ]] || fail "Preserved concurrent edits in $stage."
      rm "$stage/previous/SKILL.md" "$stage/previous/agents/openai.yaml"
      rmdir "$stage/previous/agents" "$stage/previous"
    fi
    rmdir "$stage"
  fi
  for name in $names; do
    target=$skills/$name
    [[ ! -e $target && ! -L $target ]] || continue
    mkdir "$target" "$target/agents"
    cp "$source_dir/$name/SKILL.md" "$target/"
    cp "$source_dir/$name/agents/openai.yaml" "$target/agents/"
  done
fi

installed_at "$pin" || fail 'Run the workspace installer to update the CLI.'
[[ $(skill_digest "$dest") == $companion_sha ]] || fail 'Run the workspace installer to update the skill.'
"$bin" --version
"$bin" spec >/dev/null
print "Verified project $pin and project-workspaces $companion_sha."
if (( ${#names} )); then print "Verified ${(j:, :)names}."; fi
