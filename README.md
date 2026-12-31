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

The installer adds missing Brewfile entries, clones [Oh My Zsh](https://ohmyz.sh/) if absent, links `~/.zshrc` to `~/dotfiles/.zshrc` and applies the [desktop preferences](#desktop-preferences). Review those settings before running the installer on an existing Mac.

**Existing Mac** — Review any existing `~/.zshrc` before switching. The installer stops at the linking step if it finds a different file. Save it with `mv ~/.zshrc ~/.zshrc.backup-$(date +%Y%m%d-%H%M%S)`, rerun the installer, and copy any machine-specific settings you still need into `~/.zshrc.local`. Keep that file outside the repo. To roll back, unlink the symlink and move your backup back into place.

## What’s shared

- **Antigravity and Amphetamine** come from Homebrew and the Mac App Store respectively. Before installing, sign in to the App Store and acquire the free [Amphetamine app](https://apps.apple.com/app/id937984704) once. The Brewfile uses `mas` for the installation and macOS may request administrator approval. Launching Amphetamine and starting a session are separate choices.
- **System icons** — In System Settings → Menu Bar, keep Clock and Wi-Fi visible. Show Battery with percentage on laptops only. Hide Bluetooth, Spotlight, Siri, AirDrop, VPN and Time Machine. Leave other controls as configured. Check icon visibility manually because macOS stores some switches in protected or version-specific preferences.
- **Menu bar** — In System Settings → Menu Bar → Menu Bar Controls, allow Amphetamine, Tailscale, Wispr Flow and computer-use indicators. Hide ChatGPT, Slack, Claude, Antigravity and OrbStack. Recheck after each app first registers an icon. Keep the switches for the ChatGPT helper apps separate from the main app. The installer leaves the per-device registration database and icon positions intact.

- **Development apps** include the Claude desktop app and OrbStack. Open Claude to sign in. Open OrbStack to complete its first-run setup. Existing app bundles are respected. Docker Desktop is outside this setup.
- **Command-line tools** include ripgrep (`rg`), `uv` for Python projects and `gogcli` for Google Workspace. The installer leaves an existing `~/.local/bin/gog` launcher intact. The login-shell check verifies that it takes precedence over Homebrew when present. On a new Mac, restore any private integration separately. The Brewfile supplies the CLI only.
- **Graphify** builds local code graphs. Setup installs `graphifyy==0.9.18` with `uv tool install` and Python 3.14 when `graphify` is missing. It preserves existing installations. With `uv` available, run `./graphify-setup.zsh --install` to install just this tool or `./graphify-setup.zsh --check` to check it offline. Setup never indexes repositories.
- **Karabiner-Elements (laptops only)** installs via Homebrew cask (`karabiner-elements`) and is skipped on desktop Macs (such as Mac Studio) via the `InternalBattery` check. `./karabiner-setup.zsh --install` syncs `karabiner/keyboard-brightness.json` and merges a built-in keyboard rule mapping `Shift + F1/F2` to keyboard brightness down/up (leaving `F1`/`F2` and `Option + Shift + F1/F2` untouched). On a new MacBook, installing the `.pkg` cask prompts for `sudo`, and opening Karabiner-Elements once requires approving its DriverKit extension and Input Monitoring in System Settings → Privacy & Security.
- **Brewfile** installs GitHub CLI, ChatGPT, stable Chrome, [Slack](https://formulae.brew.sh/cask/slack), VS Code (including `code`), [Wispr Flow](https://formulae.brew.sh/cask/wispr-flow) and the shell tools below. Existing copies in `/Applications` are left in place. To install only Slack, run `HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install --cask slack`. Open Slack and sign in to your workspaces on each Mac. Open Wispr Flow on each Mac to sign in and review its permission requests. If VS Code was installed manually, use its Command Palette to install the `code` command in PATH.
- **[Google Cloud CLI](https://formulae.brew.sh/cask/gcloud-cli) and [Firebase CLI](https://formulae.brew.sh/formula/firebase-cli)** use Homebrew’s existing shell path. Homebrew manages Python and Node.js for these tools. Setup checks that `gcloud` and `firebase` are available in a login shell. Verify with `gcloud --version` and `firebase --version`. Sign-in and project selection are separate from setup.
- **[Mercury CLI](https://github.com/MercuryTechnologies/mercury-cli)** installs to `~/.local/bin/mercury`. For a fresh install, `./mercury-setup.zsh --install` verifies the SHA-256 checksum of Mercury’s v0.13.2 release for the Mac’s architecture. Existing installations at that path are checked and left in place.
- **.zshrc** loads Homebrew and zsh-completions before Oh My Zsh initializes completion. The `robbyrussell` theme uses the standard Git prompt without the Git alias plugin. The shell disables the terminal bell and adds `~/.local/bin` when present.
- **Interactive tools** include fzf history search (Ctrl-R), zoxide (`z`), autosuggestions (Right Arrow) and syntax highlighting.

Keep server jobs, project helpers and machine-specific toolchains out of the shared shell. Use `~/.zshrc.local` for local overrides. Store credentials outside Git and avoid unlocking Keychain from shell startup scripts.

Run `./setup.zsh --check` to verify the shared setup. Authentication and tailnet membership are separate per-device steps.

## Desktop preferences

From this directory, run `/bin/zsh -f ./macos.zsh --check` to see differences or `/bin/zsh -f ./macos.zsh --install` to apply only these settings. The helper writes changed preferences only. It leaves running apps alone.

| Setting | Shared choice |
| --- | --- |
| Keyboard | Hold a letter to repeat, fastest repeat and shortest delay on the macOS sliders (`KeyRepeat=2`, `InitialKeyRepeat=15`) |
| Trackpad | Tap to click and light click pressure for built-in and Bluetooth trackpads |
| Apple mouse | Secondary click on the right |
| Finder | Prefer column view for folders without a saved view |
| Dock | Automatically hide and show, 28-point icons |
| Battery | Show percentage on Macs with an internal battery |

The check reads saved preferences. Relaunch affected apps or sign out and back in when convenient if a device or app still uses an earlier value. Existing per-folder Finder views, tracking speed and gestures stay intact. To roll back, restore prior values in System Settings and Finder. For a previously unset keyboard preference, remove just its override with `defaults delete -g KeyRepeat`, `defaults delete -g InitialKeyRepeat` or `defaults delete -g ApplePressAndHoldEnabled`. A later `--install` reapplies the shared choices.

### Mac Studio firewall (read-only check)

An unanswered firewall prompt can prevent unattended SSH and Screen Sharing connections. On the Mac Studio, open **System Settings → Network → Firewall**. Keep the firewall on. Under **Options**, turn off **Block all incoming connections**, enable automatic access for built-in software and leave automatic access for downloaded signed software off.

`./setup.zsh --check` (or `/bin/zsh -f ./macos.zsh --check`) verifies these settings only when macOS identifies the hardware as a Mac Studio. Other Macs skip the firewall check. The installer never changes firewall settings or app exceptions.

## API keys on a new Mac

Enable Passwords & Keychain sync in iCloud for the same Apple Account on each Mac. The setup script installs [icloud-keychain v2.0.0](https://github.com/piotrrojek/icloud-keychain/releases/tag/v2.0.0) in `~/.local/lib` and links it into `~/.local/bin`. It checks the pinned package digest, signing identity and Gatekeeper assessment. To install just this component, run `./keychain-setup.zsh --install`.

Setup installs the utility only. Each project reads its own synced items when needed. Keep service names, account selection and authentication instructions in the consuming project. Never put secrets in dotfiles, command arguments or shell history.

Other processes running as your user may invoke the utility in a signed-in session. Sync takes time and Keychain may be unavailable while locked or after a restart.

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

## Project workspaces

For a new Mac, install [Project Workspaces](https://github.com/cameronehrlich/project-workspaces) with Homebrew and copy its bundled Codex skill. Run these commands from the dotfiles checkout. They leave the rest of setup alone.

```zsh
./setup.zsh --workspaces
./setup.zsh --check-workspaces
```

Project Workspaces 0.7.0 supports GitHub `owner/repo` and GitLab.com `gitlab.com/group/subgroup/repo` in the same version 1 manifest. Update both Macs before adding GitLab repositories. Use existing Git access for each host. The installer does not configure GitLab credentials.

The CLI includes the [migration checklist](https://github.com/cameronehrlich/project-workspaces/blob/main/SPEC.md#migration-checklist) offline in `project spec` and in the companion skill. The checklist covers retiring temporary checkout links on each Mac and retesting the affected commands.

Version 0.5.0 added `project recovery --all`. Run this read-only check on each Mac to review remote branches, local work, iCloud uploads and possible misplaced credentials. Add `--offline` to skip remote access. Inspect warnings even on a successful exit. See the [recovery guide](https://github.com/cameronehrlich/project-workspaces/blob/main/GUIDE.md#recover-on-a-replacement-mac).

The CLI measures protected files and supports optional storage rules in version 1 manifests. Upgrade every Mac before adding rules. Fully uploaded downloads can qualify immediately. The seven-day hold applies to local output Trash. Use `project storage --all` to inspect local usage. Cleanup requires a separately reviewed plan. Apply shows progress by group. Use `--json --progress` to separate the final JSON on stdout from progress on stderr. Removing iCloud downloads requires the system Swift toolchain. See the [storage guide](https://github.com/cameronehrlich/project-workspaces/blob/main/SPEC.md#9-manual-local-storage).

Project Workspaces requests partial clones for new checkouts from `project init`, `project add` and `project setup`. Git checks out current files and keeps commit history. Reading older file contents may require a connection. Existing checkouts stay unchanged.

Run `project portfolio` for a read-only review of Git, uploads, output risks and backup configuration. Use `--offline` to skip remote Git checks. Review the [comparison instructions](https://github.com/cameronehrlich/project-workspaces/blob/main/SPEC.md#11-portfolio-review) before comparing private receipts between Macs.

New installs use the custom `cameronehrlich/workspaces` tap in the public Project Workspaces repository. The installer checks the tap origin and formula digest before installation. No GitHub sign-in or separate uv installation is required for this path. To upgrade a Homebrew installation from 0.3.0 through 0.6.1, first make sure the tap contains the reviewed formula. The targeted installer requests Project Workspaces and stops if the tap differs. Homebrew can also update its dependencies.

Existing managed uv installations stay with uv. Running `--workspaces` explicitly upgrades a known previous CLI and skill in place using the existing GitHub SSH connection. The installer stops on unknown versions, competing commands, local skill edits, or an interrupted update. A check runs offline without changing the installation.

To include Catchup and Distill, pass the reviewed private skills directory as the last argument to both commands. Private instructions stay outside dotfiles. Open a fresh Codex session to pick up installed skills.

When updating pins, record the reviewed source commit, the SHA-256 of `Formula/project-workspaces.rb`, and the skill digest from `shasum -a 256 SKILL.md agents/openai.yaml | shasum -a 256` in the companion directory. Retain the previous reviewed pair for upgrades. Run `python3 -m unittest discover -s tests` before publishing. If a switch was interrupted, compare the existing skill and `.workspace-update` before resuming.

## Join the tailnet

Run `./setup.zsh --tailscale` for the [standalone Tailscale app](https://tailscale.com/docs/concepts/macos-variants). If Tailscale is already installed the script opens it. Approve the macOS network extension and VPN prompts, then use the menu bar to log in to the existing tailnet. Verify the Mac appears as connected. Keep auth keys and peer details out of this repo.

## Google Cloud and Firebase on a development Mac

Homebrew installs both CLIs. Run `./setup.zsh --check` to check the login shell, then use `gcloud --version` and `firebase --version` to check each installation. Sign in separately on each Mac.

For a new development Mac that also needs [Application Default Credentials](https://cloud.google.com/docs/authentication/set-up-adc-local-dev-environment) for local application code, run these commands in Terminal and complete the browser prompts.

```zsh
gcloud auth login --update-adc
firebase login
```

The [`--update-adc` option](https://cloud.google.com/sdk/gcloud/reference/auth/login) overwrites existing application credentials. Use `gcloud auth login` without that flag for CLI-only access or to preserve an existing impersonation configuration. Keep developer sessions, generated ADC and CLI caches local and separate from server identities. Use synced Keychain for compatible secrets. Only approved file credentials belong in a trusted project's `shared/private/` directory. Keep all credentials out of Git.

To check access interactively, use `gcloud projects list` and [`firebase projects:list`](https://firebase.google.com/docs/cli). Select the intended project explicitly with `--project PROJECT_ID`. The setup script leaves authentication and global project settings alone.

## Cloudflare CLI

The Brewfile supplies Node.js. Setup installs the official [Cloudflare CLI](https://developers.cloudflare.com/cf/get-started/) from npm under the Homebrew prefix. It installs 1.2.0 on new Macs and keeps newer stable versions. To check it separately run `/bin/zsh -f ./cloudflare-setup.zsh --check`. Use `--install` to install the CLI after Homebrew Node.js is available.

Use the standard `cf` command. Run `cf auth list` first and `cf auth login --use-keyring` if needed on each Mac. The CLI refreshes its OAuth access token automatically while the refresh grant remains valid. Verify access with `cf accounts list`. Choose the intended account for each project. Avoid a shell-wide API token because it takes precedence over personal logins and directory profiles. Setup does not sign in, set an account, migrate projects or remove Wrangler. Preview individual projects with `cf migrate --dry-run` in a clean working copy.

## Keep both Macs current

Add shared packages to `Brewfile` and shell changes to `.zshrc`. Run `./setup.zsh --install`, test a new shell, review the diff and commit the changes. On the other Mac, review incoming changes before loading them, then run

```zsh
cd ~/dotfiles
git pull --ff-only
./setup.zsh --install
exec /bin/zsh -l
```

The installer skips upgrades of installed packages. Use Homebrew and app updates for new versions. Keep Xcode current through the App Store on build machines. The script leaves the selected developer directory alone. Install language runtimes and dependencies per project.
