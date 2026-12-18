# MacBook Pro and Mac Studio setup

Keep shared command-line tools and aliases here. Each Mac keeps its own credentials, Git identity, project paths and app preferences. Run the commands below from the root of this checkout.

## First use on each Mac

1. Install the [Apple command line tools](https://developer.apple.com/xcode/resources/) with `xcode-select --install` if needed. Use the Zsh that ships with macOS.
2. Install [Homebrew](https://brew.sh/) and follow its shell setup instructions.
3. Run `brew bundle install --file=Brewfile`. Check the result with `brew bundle check --file=Brewfile`.
4. Run `gh auth status`. If signed out, run `gh auth login --hostname github.com --git-protocol https --web` and choose the GitHub CLI credential helper. Verify with `gh api user --jq .login`.
5. Install [Oh My Zsh](https://ohmyz.sh/#install) if needed. Keep your theme and plugin choices in ~/.zshrc.

On a second Mac you can install `gh` first with `brew install gh`, sign in, then run `gh repo clone cameronehrlich/setup` and `cd setup`. Changes on one Mac reach the other after you commit, push and pull them.

## Enable the shared settings

Choose a permanent location for this checkout first. Back up ~/.zshrc before editing. Replace any existing lines that load autosuggestions, fzf, zoxide and syntax highlighting with one source line at the end of ~/.zshrc, after Oh My Zsh. Print that line with

```zsh
printf 'source "%s/shell.zsh"\n' "$PWD"
```

Open a new terminal. Try Ctrl-R for history search, `z` for directory jumping and `be` for `bundle exec`.

Preview the Git aliases with `git config --file ./gitconfig --list`. To enable them once per Mac, run

```sh
git config --global --get-all include.path | grep -Fxq "$PWD/gitconfig" ||
  git config --global --add include.path "$PWD/gitconfig"
git config --get alias.st
```

Set your Git name and email separately on each Mac or per repository. The shared file leaves push behavior, credentials and merge preferences alone. To disconnect, remove the source line and run `git config --global --fixed-value --unset-all include.path "$PWD/gitconfig"` before moving this directory.

## Project-specific tools

- For iOS builds, install Xcode on the build machine and check the active developer directory with `xcode-select -p`.
- Follow each project's Ruby version and Gemfile. For projects using CocoaPods through Bundler, run `bundle install` followed by `bundle exec pod install`.
- Install editors, VPN clients, Git LFS and merge tools only where needed. Keep tokens, SSH keys, signing certificates and local secrets out of this repository.
