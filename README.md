# Mac Setup

![Mac OS](https://img.shields.io/badge/mac%20os-000000?style=for-the-badge&logo=macos&logoColor=F0F0F0)
![Shell Script](https://img.shields.io/badge/shell_script-%23121011.svg?style=for-the-badge&logo=gnu-bash&logoColor=white)
![Ruby](https://img.shields.io/badge/ruby-%23CC342D.svg?style=for-the-badge&logo=ruby&logoColor=white)

Set up a Mac with shared terminal, editor, and macOS preferences and a separate
Brewfile, Git identity, and Raycast command set for work or private use.

| Profile | Core packages | Optional App Store apps | Raycast commands |
| --- | --- | --- | --- |
| `work` | [Brewfile](work/Brewfile) | [Brewfile.app-store](work/Brewfile.app-store) | QR code, browser tab URL, and admin shortcuts |
| `private` | [Brewfile](private/Brewfile) | [Brewfile.app-store](private/Brewfile.app-store) | QR code |

## Set up a new Mac

Keep your Mac admin password handy for Homebrew or app installers. Both
profiles require an Apple silicon Mac running macOS 14 or later. Use macOS 15
or later for [official Homebrew support](https://docs.brew.sh/Installation#macos-requirements).
Mac App Store sign-in is only needed for the optional app installation.

Install the Apple Command Line Tools if they aren't already installed:

```shell
xcode-select --install
```

Wait for the installer to finish, then clone the repo. Use the script in the
checkout so the bootstrap, config files, and Brewfiles are from the same
revision.

```shell
git clone https://github.com/DannySeidel/mac-setup.git "$HOME/.config-files"
```

If you prefer SSH, [add the Mac's public SSH key to GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account)
first and use `git@github.com:DannySeidel/mac-setup.git` as the clone URL. SSH
is already included with macOS.

### Check before installing

Use the Up and Down arrow keys to highlight **Work** or **Private**, then
press Enter. Without an interactive terminal, pass `work` or `private` on
standard input. The check verifies the platform, Command Line Tools, and
checkout, then reports any missing profile files and conflicts with existing
config paths. It doesn't clone, install anything, or modify files. Fix any
reported problems before continuing.

```shell
/bin/bash "$HOME/.config-files/scripts/mac-setup.sh" --check
```

The check requires a local checkout. It doesn't check App Store sign-in or
whether individual packages can be downloaded.

### Run setup

```shell
/bin/bash "$HOME/.config-files/scripts/mac-setup.sh"
```

Choose the same profile. Setup runs the preflight again before installing any
packages. You can run setup directly if you don't need a separate check.

### Apply configs without installing software

With the repo already at `~/.config-files`, run:

```shell
/bin/bash "$HOME/.config-files/scripts/mac-setup.sh" --config-only
```

Choose **Work** or **Private**. Setup checks for conflicting files, links the
shared configs and the selected Git identity and Raycast scripts, and applies
Dock, menu bar, and keyboard preferences. It doesn't clone the repo or install
anything, including Command Line Tools, Homebrew, NvChad, or App Store apps.
It configures the GPG prompt only if `gpgconf` and `pinentry-mac` are already on `PATH`.

## What setup does

1. Asks for `work` or `private` and checks platform compatibility, Command Line
   Tools, and config paths. If it opens Apple's tools installer, finish the
   installation and rerun setup.
2. Links `~/.config/karabiner` before installing packages so the Karabiner
   service can't create a competing default directory. Then setup finds or
   installs Homebrew and installs missing formulae, casks, and VS Code
   extensions from the selected core Brewfile. Setup skips
   routine upgrades and cache cleanup. Homebrew may still upgrade a dependency
   needed by a new package. It also installs NvChad if there is no existing
   Neovim config.
3. Links the remaining shared Zsh, Powerlevel10k, Vim, VS Code, and Git configs,
   and selects the profile's Git email, signing-key ID, and Raycast commands.
   Existing correct links are kept. If a different file or link is already
   there, setup stops; move the conflict aside before rerunning.
4. Applies [Dock](scripts/configure-dock.sh), [menu bar](scripts/configure-menubar.sh),
   and [keyboard](scripts/configure-keyboard.sh) preferences. Then it configures
   GnuPG to use `pinentry-mac` and reloads the agent. It does not import signing keys.
5. Reports that App Store apps were deferred and prints the command to install
   them separately.

Setup stops when a step fails. To rerun just software installation or config
linking, pass the profile explicitly, for example:

```shell
/bin/bash "$HOME/.config-files/scripts/install-software.sh" private
/bin/bash "$HOME/.config-files/scripts/link-config.sh" private
```

### Install Mac App Store apps

When you're ready, sign into the App Store with the Apple Account that owns
your apps. Run the command below with your profile (`private` or `work`). It
only installs `mas` and the apps listed in that profile's `Brewfile.app-store`.

```shell
/bin/bash "$HOME/.config-files/scripts/install-software.sh" --app-store private
```

If an app fails to download, fix the reported error and rerun the same command.
You don't need to rerun core setup.

## After setup

- **Terminal:** Open a new Zsh terminal to pick up Homebrew and the linked shell
  config. It finds Homebrew on `PATH` or in its standard macOS locations and
  loads optional tools such as `rbenv` and `nvm` only if installed.
- **Accent menu:** In an app that supports it, hold a letter such as `a` or `o`
  to see its variants instead of repeating the letter. Quit and reopen an
  already-running app if it hasn't picked up the change.
- **Keyboard layouts:** Setup selects **U.S. International - PC**, enables
  **German**, and turns off other keyboard layouts without removing input
  methods. **Fn/Globe** switches input sources. Setup disables Spotlight's
  **Command-Space** shortcut without assigning one in Raycast. Log out and
  back in if macOS hasn't picked up the new key settings.
- **Karabiner-Elements:** Open its Settings and approve the requested
  [macOS permissions](https://karabiner-elements.pqrs.org/docs/getting-started/installation/).
  Setup doesn't grant those permissions. The shared profile uses an ANSI
  virtual keyboard: tap Caps Lock for Escape, hold it with another key for
  Control, and press Escape for Caps Lock.
- **Raycast:** Sign in and enable [Cloud Sync](https://manual.raycast.com/cloud-sync)
  to restore your synced settings. Cloud Sync does not copy local Script Command
  files. In **Settings > Script Commands > Add Script Directory**, add
  `~/.config-files/raycast/scripts` once. Setup points that path at the selected
  profile. Remove any separately registered profile directory to avoid duplicates.
- **Git identity and signing:** Setup links `~/.gitconfig-profile` to the
  selected Work or Private Git config on each Mac. Its email and signing-key
  fingerprint are the defaults for all repositories in that macOS user account,
  regardless of folder. Repository-local overrides still take precedence. Import
  the matching GPG private key from a secure backup before committing. **Save in
  Keychain** at the passphrase prompt is optional and saves the passphrase, not
  the key.
- **Containers:** Run `colima start` before using Docker. Both profiles install
  Colima and the Docker CLI, not Docker Desktop.
- **Manual imports:** rcmd Classic settings, [app settings](app-settings/),
  and [iTerm settings](iterm/) are not restored automatically. The
  [file conversion helper](automations/change-filetype.sh) is available but
  not run by setup.

## Update an existing Mac

```shell
git -C "$HOME/.config-files" pull --ff-only
```

Pulling updates the files the symlinks point to, but does not install new
packages or reapply macOS preferences. Rerun the software installer for your
profile to install missing packages, or use `mac-setup.sh --config-only` to
reapply configs and preferences without installing software.
To switch profiles, move aside the existing `~/.gitconfig-profile` and
`~/.config-files/raycast/scripts` symlinks before selecting the other profile.
Switching profiles doesn't uninstall packages from the previous profile.

### Upgrade packages and clean up separately

To upgrade core packages from a profile, use its Brewfile explicitly:

```shell
brew bundle upgrade --file "$HOME/.config-files/private/Brewfile"
```

Use `Brewfile.app-store` instead to upgrade the App Store apps in that profile.

Cleanup is separate and applies to Homebrew globally, not just that profile.
Preview what would be removed before running it:

```shell
brew cleanup --dry-run
brew cleanup
```

Use `brew cleanup --prune=all` only if you intend to purge the download cache.

## Test setup changes

On macOS with Command Line Tools and Python 3, run this from the checkout:

```shell
python3 tests/test_setup.py -v
```

The tests use disposable homes and stub package installs, network calls,
GnuPG, and GUI commands. They cover both profiles, reruns, preflight conflicts,
failed installs, App Store retries, terminal startup, and Raycast script links.

For a GUI smoke test, use a clean Mac or a disposable Apple silicon macOS VM
with a desktop session. Run `--check`, then setup. Confirm the Dock and
fullscreen menu bar settings, register the Raycast script directory and check
the commands for the selected profile, and verify that GnuPG uses the graphical
passphrase prompt with a disposable signing key. These checks are not part of
the automated suite.
