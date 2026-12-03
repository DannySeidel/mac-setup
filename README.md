# Mac Setup

![Mac OS](https://img.shields.io/badge/mac%20os-000000?style=for-the-badge&logo=macos&logoColor=F0F0F0)
![Shell Script](https://img.shields.io/badge/shell_script-%23121011.svg?style=for-the-badge&logo=gnu-bash&logoColor=white)
![Ruby](https://img.shields.io/badge/ruby-%23CC342D.svg?style=for-the-badge&logo=ruby&logoColor=white)

Set up a Mac with shared terminal, editor, and macOS preferences and a separate
Brewfile, Git identity, and Raycast command set for work or private use.

| Profile | Packages | Raycast commands |
| --- | --- | --- |
| `work` | [work/Brewfile](work/Brewfile) | QR code, browser tab URL, and admin shortcuts |
| `private` | [private/Brewfile](private/Brewfile) | QR code |

## Set up a new Mac

Sign into the Mac App Store with the Apple Account that owns your apps. Keep
your Mac admin password handy for Homebrew or app installers. The private
profile includes Ardia, which requires Apple silicon and macOS 14 or later.

Install the Apple Command Line Tools if they aren't already installed:

```shell
xcode-select --install
```

Wait for the installer to finish, then clone and run the script from the
checkout. This uses the current default branch instead of a potentially cached
raw `main` URL. Homebrew is installed by setup if needed.

```shell
git clone https://github.com/DannySeidel/mac-setup.git "$HOME/.config-files" &&
  /bin/bash "$HOME/.config-files/scripts/mac-setup.sh"
```

If you prefer SSH, [add the Mac's public SSH key to GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account)
first and use `git@github.com:DannySeidel/mac-setup.git` as the clone URL. SSH
is already included with macOS.

### Optional: download the bootstrap

Run this in an interactive Terminal. The download is pinned to a known
bootstrap revision to avoid a stale raw `main` URL. If the checkout doesn't
exist, the bootstrap clones the default branch **over SSH**. It reuses an
existing checkout without pulling updates.

```shell
(
  bootstrap=$(mktemp) || exit 1
  trap 'rm -f "$bootstrap"' EXIT
  curl -fsSL \
    https://raw.githubusercontent.com/DannySeidel/mac-setup/f3b09ab6f311e0e2e9bbab9f2e7d7ec169802b42/scripts/mac-setup.sh \
    -o "$bootstrap" &&
    /bin/bash "$bootstrap"
)
```

## What setup does

1. Asks for `work` or `private` and checks the Command Line Tools and checkout.
   If it opens Apple's tools installer, finish the installation and rerun setup.
2. Finds or installs Homebrew and runs the selected Brewfile for formulae,
   casks, App Store apps, and VS Code extensions. It installs NvChad if there
   is no existing Neovim config, then runs `brew cleanup --prune=all`.
3. Links the shared Zsh, Powerlevel10k, Vim, VS Code, Git, and Karabiner configs,
   and selects the profile's Git email, signing-key ID, and Raycast commands.
   Existing correct links are kept. If a different file or link is already
   there, setup stops; move the conflict aside before rerunning.
4. Applies [Dock](scripts/configure-dock.sh) and
   [menu bar](scripts/configure-menubar.sh) preferences, then configures GnuPG
   to use `pinentry-mac` and reloads the agent. It does not import signing keys.

Setup stops when a step fails. To rerun just software installation or config
linking, pass the profile explicitly, for example:

```shell
/bin/bash "$HOME/.config-files/scripts/install-software.sh" private
/bin/bash "$HOME/.config-files/scripts/link-config.sh" private
```

## After setup

- **Raycast:** In **Settings > Script Commands > Add Script Directory**, add
  `~/.config-files/raycast/scripts` once. Setup points that path at the selected
  profile. Remove any separately registered profile directory to avoid duplicates.
- **Git signing:** Import the matching GPG private key from a secure backup
  before committing. **Save in Keychain** at the passphrase prompt is optional
  and saves the passphrase, not the key.
- **Containers:** Run `colima start` before using Docker. Both profiles install
  Colima and the Docker CLI, not Docker Desktop.
- **Manual imports:** rcmd Classic settings, [app settings](app-settings/),
  [iTerm settings](iterm/), and the [Raycast export](raycast/) are not restored
  automatically. The [file conversion helper](automations/change-filetype.sh)
  is available but not run by setup.

## Update an existing Mac

```shell
git -C "$HOME/.config-files" pull --ff-only
```

Pulling updates the files the symlinks point to, but does not install new
packages or reapply macOS preferences. Rerun the software installer for your
profile to update packages, or rerun `mac-setup.sh` to reapply setup. To switch
profiles, move aside the existing `~/.gitconfig-profile` and
`~/.config-files/raycast/scripts` symlinks before selecting the other profile.
Switching profiles doesn't uninstall packages from the previous profile.
