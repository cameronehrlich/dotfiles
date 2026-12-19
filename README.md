# macOS dotfiles

Shared shell and desktop setup for a MacBook Pro and Mac Studio. Each Mac has its own SSH key, Git identity and Tailscale login.

## Set up a Mac

Use macOS `/bin/zsh`. Install Apple's Command Line Tools with `xcode-select --install` if needed, then install [Homebrew](https://brew.sh/) and follow its PATH instructions. On a fresh Mac, start with HTTPS so you can set up SSH later.

```zsh
git clone https://github.com/cameronehrlich/dotfiles.git ~/dotfiles
cd ~/dotfiles
./setup.zsh --install
exec /bin/zsh -l
```

ChatGPT is the first desktop app in the Brewfile. If you want it before cloning this repo, run `brew install --cask chatgpt` after installing Homebrew. Open ChatGPT and sign in on each Mac.

The installer adds missing Brewfile entries, clones [Oh My Zsh](https://ohmyz.sh/) if absent, links `~/.zshrc` to `~/dotfiles/.zshrc` and enables hold-to-repeat. Relaunch open apps to pick up the keyboard change. To restore the macOS keyboard default, run `defaults delete -g ApplePressAndHoldEnabled`.

**Existing Mac** — Review any existing `~/.zshrc` before switching. The installer stops at the linking step if it finds a different file. Save it with `mv ~/.zshrc ~/.zshrc.backup-$(date +%Y%m%d-%H%M%S)`, rerun the installer, and copy any machine-specific settings you still need into `~/.zshrc.local`. Keep that file outside the repo. To roll back, unlink the symlink and move your backup back into place.

## What’s shared

- **Brewfile** installs GitHub CLI, ChatGPT, stable Chrome, [Slack](https://formulae.brew.sh/cask/slack), VS Code (including `code`), [Wispr Flow](https://formulae.brew.sh/cask/wispr-flow) and the shell tools below. Existing copies in `/Applications` are left in place. To install only Slack, run `HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install --cask slack`. Open Slack and sign in to your workspaces on each Mac. Open Wispr Flow on each Mac to sign in and review its permission requests. If VS Code was installed manually, use its Command Palette to install the `code` command in PATH.
- **[Google Cloud CLI](https://formulae.brew.sh/cask/gcloud-cli) and [Firebase CLI](https://formulae.brew.sh/formula/firebase-cli)** use Homebrew’s existing shell path. Homebrew manages Python and Node.js for these tools. Setup checks that `gcloud` and `firebase` are available in a login shell. Verify with `gcloud --version` and `firebase --version`. Sign-in and project selection are separate from setup.
- **[Mercury CLI](https://github.com/MercuryTechnologies/mercury-cli)** installs to `~/.local/bin/mercury`. For a fresh install, `./mercury-setup.zsh --install` verifies the SHA-256 checksum of Mercury’s v0.13.2 release for the Mac’s architecture. Existing installations at that path are checked and left in place. Use `with-api-key mercury-personal mercury accounts list` or `with-api-key mercury-business mercury accounts list` in a private terminal to select the account explicitly.
- **.zshrc** loads Homebrew and zsh-completions before Oh My Zsh initializes completion. The `robbyrussell` theme uses the standard Git prompt without the Git alias plugin. The shell disables the terminal bell and adds `~/.local/bin` when present.
- **Interactive tools** include fzf history search (Ctrl-R), zoxide (`z`), autosuggestions (Right Arrow) and syntax highlighting.

Keep server jobs, project helpers and machine-specific toolchains out of the shared shell. Use `~/.zshrc.local` for local overrides. Store credentials outside Git and avoid unlocking Keychain from shell startup scripts.

Run `./setup.zsh --check` to verify the shared setup. Authentication and tailnet membership are separate per-device steps.

## API keys on a new Mac

Enable Passwords & Keychain sync in iCloud for the same Apple Account on each Mac. The setup script installs [icloud-keychain v2.0.0](https://github.com/piotrrojek/icloud-keychain/releases/tag/v2.0.0) in `~/.local/lib` and links it into `~/.local/bin`. It checks the pinned package digest, signing identity and Gatekeeper assessment. To install just this component, run `./keychain-setup.zsh --install`.

Use `with-api-key SERVICE COMMAND [ARGS...]` to load a key for one trusted command. The supported service names are `openai`, `cloudflare`, `mercury-business` and `mercury-personal`. All use account `api` inside this utility’s synced Keychain group. Installation does not create credentials. Only use `openai` after explicitly provisioning a current key. Keep the Cloudflare account selected for each project separate from the shared `cloudflare` entry.

The helper can retrieve entries without a prompt in a signed-in session. Other processes running as your user may invoke it too. Avoid running untrusted code in that session. Sync takes time and the Keychain may be unavailable after a restart or while locked. Never put a key in command arguments, dotfiles or shell history.

To check a synced item without printing its value, run `icloud-keychain get --sync mercury-business api >/dev/null && echo Available`. To rotate one, use a hidden prompt in an interactive Zsh shell with tracing off. The example creates or replaces the optional OpenAI entry across devices. Verify provider access on both Macs before retiring the old value.

```zsh
(
  unsetopt xtrace
  read -rs 'newkey?New OpenAI key: ' || exit 1
  print
  [[ -n $newkey ]] || exit 1
  print -rn -- "$newkey" | icloud-keychain set --sync --stdin --raw openai api
)
```

## GitHub and SSH

Run `gh auth status` first. If needed, run `gh auth login --hostname github.com --git-protocol https --web`. Confirm your account with `gh api user --jq .login`. Configure your commit name and email locally, outside this public repo.

Create a separate authentication key for each device. If `~/.ssh/id_ed25519` already exists, inspect its public fingerprint first and **do not overwrite it**. Choose a descriptive device name when uploading.

```zsh
ssh-keygen -t ed25519 -a 64 -C "$(scutil --get ComputerName) GitHub"
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
gh auth refresh -h github.com -s admin:public_key
gh ssh-key add ~/.ssh/id_ed25519.pub --title "$(scutil --get ComputerName)"
ssh -T git@github.com
```

For a passphrase-free key, use `ssh-add ~/.ssh/id_ed25519` instead of the Keychain command. Only upload the public `.pub` file. Compare the first host prompt with [GitHub’s SSH fingerprints](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints). GitHub's successful greeting exits with status 1 because it offers no shell. After verifying the username, switch this checkout with `git remote set-url origin git@github.com:cameronehrlich/dotfiles.git`.

## Join the tailnet

Run `./setup.zsh --tailscale` for the [standalone Tailscale app](https://tailscale.com/docs/concepts/macos-variants). If Tailscale is already installed the script opens it. Approve the macOS network extension and VPN prompts, then use the menu bar to log in to the existing tailnet. Verify the Mac appears as connected. Keep auth keys and peer details out of this repo.

## Google Cloud and Firebase on a development Mac

Homebrew installs both CLIs. Run `./setup.zsh --check` to check the login shell, then use `gcloud --version` and `firebase --version` to check each installation. Sign in separately on each Mac.

For a new development Mac that also needs [Application Default Credentials](https://cloud.google.com/docs/authentication/set-up-adc-local-dev-environment) for local application code, run these commands in Terminal and complete the browser prompts.

```zsh
gcloud auth login --update-adc
firebase login
```

The [`--update-adc` option](https://cloud.google.com/sdk/gcloud/reference/auth/login) overwrites existing application credentials. Use `gcloud auth login` without that flag for CLI-only access or to preserve an existing impersonation configuration. Keep developer sessions and server identities separate. Keep credentials and CLI caches out of Git and shared folders.

To check access interactively, use `gcloud projects list` and [`firebase projects:list`](https://firebase.google.com/docs/cli). Select the intended project explicitly with `--project PROJECT_ID`. The setup script leaves authentication and global project settings alone.

## Keep both Macs current

Add shared packages to `Brewfile` and shell changes to `.zshrc`. Run `./setup.zsh --install`, test a new shell, review the diff and commit the changes. On the other Mac, review incoming changes before loading them, then run

```zsh
cd ~/dotfiles
git pull --ff-only
./setup.zsh --install
exec /bin/zsh -l
```

The installer skips upgrades of installed packages. Use Homebrew and app updates for new versions. Keep Xcode current through the App Store on build machines. The script leaves the selected developer directory alone. Install language runtimes and dependencies per project.
