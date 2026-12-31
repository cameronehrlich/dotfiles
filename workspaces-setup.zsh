#!/bin/zsh -f
# New installs use Homebrew. Preserve the installer used by existing uv setups.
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
pin=36430e8c2ba28d51c5778f28604fb5b96322f727
v061_pin=2345a5f63650ade98e6bf2622bbb654eb1edb970
v060_pin=c95442011f4efb58675242408e7cedac04334fed
v051_pin=4c9b543ad3e4e147627166f618c002ffc3971f27
v050_pin=665def4b551e277d3a38346a71244c2a5b6ba6fd
v042_pin=e98d7ec78b3b1e48ba61d817ed78a108ac4461c1
v041_pin=be0207d7d561450c8daba4761c59fb6e14827a87
v040_pin=88c6f0efe703b0348b58ba016b6a3e187ea2c8d5
v031_pin=7ed1e42fe267ad375062c49ba844e6d961a540e4
# Version 0.3.0 and 0.3.1 ship the same skill.
v030_pin=11f63ff4988dc061dd19bf42cfca27e847cad0a9
companion_sha=2c095580a89df5b36855beff46565634c1078dfe4a3170348e1a2e565fabfe70
v061_skill_sha=5a17a04bb221df07326b84b73caf1140dbfb84d1377e1779d6e2b3ad3189c805
v060_skill_sha=b9b009fa500ba59f355469030dd2dc1c838f8f16089ec38b2b82b5eb781b6b64
v051_skill_sha=d59e6162b591b25c077c069c5634d066359f1b2a0e9349c0942f7f2f9b7436a6
v050_skill_sha=b0d092ccd2381feb48cf35fb3b281ab96ca94ba79381f7e80edf4ee88433ed14
# Versions 0.4.1 and 0.4.2 ship the same skill.
v041_skill_sha=23e053532e07250e8b2189fccc9ce48e24e73463fb7980fbb8eff6b8e4c5cd57
v040_skill_sha=b655c95a969ef92d8e1d0fc9c1b9688af8def9c03dd408934838dfe82ec0db9e
v03_skill_sha=1e3bb1f3f1108d2375258625f1d21c7f110ff5adeb434feea4f6651c09c0c2e4
formula_sha=a7b22e36f84dad076173e08bc95ce90332c566e96db36cc5b882e1e0a49dc59d
v061_formula_sha=d095f0aa0cda63053d2dcc0352cf8d968a218ae46587696ea9e787ef49a9002c
v060_formula_sha=e85a85ab13765faadecef2aeede2a8175fbbf14b9aacecf8d30465fdb9d5d86c
v051_formula_sha=150785b5234a4f3ed3e955df021fb96f06374caab4a5b0bcbdeaa0e0d18a8e6c
v050_formula_sha=6322bcd6559a1e5e7802211e3a05612384dcd768f34c99d2c7cfcde05cc98cc7
v042_formula_sha=3b3cc9089b02943a1aa29780d3b09eec28579268f6a89a16b7051676e85d6ce7
v041_formula_sha=fbd73ea263dec0871f554637dc1763c93a213aa539261c6fe0bbf70db70a8411
v040_formula_sha=41f9ac38c698b83bc57aed65a5f4144fadf1903ecf96c80fc1c8d083630a7433
v031_formula_sha=05ca8fc1b2d78b19b7d7f9fee76adfa44e996032606b0751ca26532b75e7885c
v030_formula_sha=28888fc561b751e3c5c4037671c72ab44bee034247d725325a297a0f2f83f7ee
tap=cameronehrlich/workspaces
tap_url=https://github.com/cameronehrlich/project-workspaces.git
previous_pin=a26bd33340256bc42a374392bda5029280e3f367
previous_sha=971eb864231a21fc786caaaa3f10ab94181abf117d585b28fa439c55488c3d55
legacy_pin=a630fb187983f07352341b8767ab3a4bd6e120db
legacy_sha=ae54cc1f17fbeb454125cde11d5143d0d798cafdfd2ce1f98ced461ffe9a11b0
repo=ssh://git@github.com/cameronehrlich/project-workspaces.git
export UV_PYTHON_DOWNLOADS=never GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND='ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o ForwardAgent=no'
export PATH="$HOME/.local/bin:$PATH"
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1
if [[ $mode == --check ]]; then export UV_OFFLINE=1; fi
# An unavailable uv binary or a broken link must not turn an upgrade into a second install.
if (( $+commands[uv] )); then
  tool=$(uv tool dir)/project-workspaces
  bin=$(uv tool dir --bin)/project
else
  tool=${UV_TOOL_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/uv/tools}/project-workspaces
  bin=${UV_TOOL_BIN_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}/project
fi
if [[ -e $tool || -L $tool ]]; then
  (( $+commands[uv] )) || fail 'Restore uv to check the existing Project Workspaces installation.'
  manager=uv
else
  [[ ! -L $bin || -e $bin ]] || fail 'Review the existing broken project link.'
  manager=brew
  (( $+commands[brew] )) || fail 'Install Homebrew first.'
  prefix=$(brew --prefix)
  bin=$prefix/bin/project
  tool=$prefix/opt/project-workspaces
  companion=$tool/share/project-workspaces/skills/project-workspaces
fi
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

reviewed_formula() {
  local digest
  [[ -f $1 && ! -L $1 ]] || return 1
  digest=$(shasum -a 256 "$1") || return 1
  [[ ${digest%% *} == ${2:-$formula_sha} ]]
}

installed_at() {
  if [[ $manager == brew ]]; then
    local expected expected_skill=$v03_skill_sha
    case "$1" in
      "$pin") expected=$formula_sha; expected_skill=$companion_sha ;;
      "$v061_pin") expected=$v061_formula_sha; expected_skill=$v061_skill_sha ;;
      "$v060_pin") expected=$v060_formula_sha; expected_skill=$v060_skill_sha ;;
      "$v051_pin") expected=$v051_formula_sha; expected_skill=$v051_skill_sha ;;
      "$v050_pin") expected=$v050_formula_sha; expected_skill=$v050_skill_sha ;;
      "$v042_pin") expected=$v042_formula_sha; expected_skill=$v041_skill_sha ;;
      "$v041_pin") expected=$v041_formula_sha; expected_skill=$v041_skill_sha ;;
      "$v040_pin") expected=$v040_formula_sha; expected_skill=$v040_skill_sha ;;
      "$v031_pin") expected=$v031_formula_sha ;;
      "$v030_pin") expected=$v030_formula_sha ;;
      *) return 1 ;;
    esac
    [[ -x $bin && $bin -ef $tool/bin/project ]] &&
      reviewed_formula "$tool/.brew/project-workspaces.rb" "$expected" &&
      [[ $(skill_digest "$companion") == $expected_skill ]]
    return
  fi
  [[ ! -L $tool && -x $bin && $bin -ef $tool/bin/project &&
     ! -L $tool/uv-receipt.toml && -f $tool/uv-receipt.toml ]] &&
    grep -Fq "$repo?rev=$1\"" "$tool/uv-receipt.toml"
}

# Check every destination before changing anything. Allow a retry after a partial upgrade.
if (( $+commands[project] )) && [[ ! ${commands[project]} -ef $bin ]]; then
  fail 'Another project command is on PATH.'
fi
if [[ -e $bin || -L $bin || -e $tool || -L $tool ]]; then
  installed_at "$pin" || installed_at "$v061_pin" || installed_at "$v060_pin" || installed_at "$v051_pin" || installed_at "$v050_pin" || installed_at "$v042_pin" || installed_at "$v041_pin" || installed_at "$v040_pin" || installed_at "$v031_pin" || installed_at "$v030_pin" || installed_at "$previous_pin" || installed_at "$legacy_pin" || fail 'Review the existing CLI source or revision.'
fi
current=missing
if [[ -e $dest || -L $dest ]]; then
  current=$(skill_digest "$dest") || fail 'Review the local workspace skill structure.'
  [[ $current == $companion_sha || $current == $v061_skill_sha || $current == $v060_skill_sha || $current == $v051_skill_sha || $current == $v050_skill_sha || $current == $v041_skill_sha || $current == $v040_skill_sha || $current == $v03_skill_sha ||
     $current == $previous_sha || $current == $legacy_sha ]] ||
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
  if [[ $manager == uv && $current != $companion_sha ]]; then
    scratch=$(mktemp -d)
    trap 'rm -r -- "$scratch"' EXIT
    git init -q "$scratch"
    git -C "$scratch" fetch -q --depth=1 --no-tags "$repo" "$pin"
    git -C "$scratch" archive "$pin" skills/project-workspaces | tar -xf - -C "$scratch"
    companion=$scratch/skills/project-workspaces
    [[ $(skill_digest "$companion") == $companion_sha ]] || fail 'Check the reviewed skill digest.'
  fi
  if ! installed_at "$pin"; then
    if [[ $manager == uv ]]; then
      uv tool install --no-python-downloads --reinstall "git+$repo@$pin"
    else
      tap_dir=$(brew --repository "$tap")
      if [[ ! -e $tap_dir && ! -L $tap_dir ]]; then
        brew tap "$tap" "$tap_url"
      fi
      [[ ! -L $tap_dir && $(git -C "$tap_dir" config --local --get-all remote.origin.url) == $tap_url ]] ||
        fail 'Review the existing workspace tap remote.'
      reviewed_formula "$tap_dir/Formula/project-workspaces.rb" ||
        fail 'The tap formula differs from the reviewed version. Check the tap and installer revisions.'
      if installed_at "$v061_pin" || installed_at "$v060_pin" || installed_at "$v051_pin" || installed_at "$v050_pin" || installed_at "$v042_pin" || installed_at "$v041_pin" || installed_at "$v040_pin" || installed_at "$v031_pin" || installed_at "$v030_pin"; then
        brew upgrade "$tap/project-workspaces"
      else
        brew install "$tap/project-workspaces"
      fi
    fi
  fi
  installed_at "$pin" || fail 'Check the new CLI before installing skills.'
  "$bin" spec >/dev/null
  mkdir -p "$skills"
  if [[ $current != $companion_sha ]]; then
    # A stable, exclusive staging path also makes an interrupted switch discoverable.
    mkdir "$stage" || fail "Review the existing update in $stage."
    cp -R "$companion" "$stage/new"
    [[ $(skill_digest "$stage/new") == $companion_sha ]] || fail "Check staged files in $stage."
    if [[ $current != missing ]]; then
      if [[ $(skill_digest "$dest") != $current ]]; then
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
    if [[ $current != missing ]]; then
      [[ $(skill_digest "$stage/previous") == $current ]] || fail "Preserved concurrent edits in $stage."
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
print "Verified $manager project $pin and project-workspaces $companion_sha."
if (( ${#names} )); then print "Verified ${(j:, :)names}."; fi
