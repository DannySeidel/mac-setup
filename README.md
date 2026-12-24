# Mac Setup

![Mac OS](https://img.shields.io/badge/mac%20os-000000?style=for-the-badge&logo=macos&logoColor=F0F0F0)
![Shell Script](https://img.shields.io/badge/shell_script-%23121011.svg?style=for-the-badge&logo=gnu-bash&logoColor=white)
![Ruby](https://img.shields.io/badge/ruby-%23CC342D.svg?style=for-the-badge&logo=ruby&logoColor=white)

Set up a Mac with shared terminal, editor, and macOS preferences and a separate
Brewfile, Git identity, and Raycast command set for work or private use. Choose a
profile for each Mac during setup; the checkout itself is the same on both Macs.

## Which command do I run?

These commands assume the repo is already at `~/.config-files`. If it isn't,
start with [Set up a new Mac](#set-up-a-new-mac).

| Task | Command | What it does |
| --- | --- | --- |
| Set up a new Mac | `/bin/bash "$HOME/.config-files/scripts/mac-setup.sh"` | Installs core software, applies configs, then installs optional Homebrew and App Store apps. |
| Set up without App Store apps | `/bin/bash "$HOME/.config-files/scripts/mac-setup.sh" --skip-app-store` | Runs full setup but leaves out the App Store step. |
| Check before setup | `/bin/bash "$HOME/.config-files/scripts/mac-setup.sh" --check` | Checks prerequisites and config conflicts without changing anything. |
| Apply configs only | `/bin/bash "$HOME/.config-files/scripts/mac-setup.sh" --config-only` | Links configs and applies macOS preferences without installing software. |
| Apply Finder defaults only | `/bin/bash "$HOME/.config-files/scripts/configure-finder.sh"` | Shows the path and status bars, hides sidebar tags, and defaults Icon View to Snap to Grid. |
| Apply the Dock layout only | `/bin/bash "$HOME/.config-files/scripts/configure-dock.sh" private` | Applies Dock preferences and pinned apps. Use `work` for the Work layout. |
| Apply the menu bar order only | `/bin/bash "$HOME/.config-files/scripts/configure-menubar-order.sh" private` | Applies the Private positions on macOS 27. Use `work` for Work or omit the profile to use Work. |
| Update a checkout | `git -C "$HOME/.config-files" pull --ff-only` | Updates linked files. Doesn't switch profiles, install packages, or reapply macOS preferences. |

| Profile | Core packages | Optional Homebrew apps | App Store apps | Git identity | Raycast commands |
| --- | --- | --- | --- | --- | --- |
| `work` | [Brewfile](work/Brewfile) | [Brewfile.optional](work/Brewfile.optional) | [Brewfile.app-store](work/Brewfile.app-store) | [Work Git config](work/git/.gitconfig) | QR code, browser tab URL, and admin shortcuts |
| `private` | [Brewfile](private/Brewfile) | [Brewfile.optional](private/Brewfile.optional) | [Brewfile.app-store](private/Brewfile.app-store) | [Private Git config](private/git/.gitconfig) | QR code |

## Set up a new Mac

Both profiles require an Apple silicon Mac running macOS 14 or later. Use macOS
15 or later for [official Homebrew support](https://docs.brew.sh/Installation#macos-requirements).
Keep your Mac admin password handy for Homebrew or app installers. After applying
the core configs, full setup pauses before installing App Store apps. Open the
Mac App Store, sign in with the Apple Account that owns the apps, then return to
the terminal and type `yes` to continue. Type `skip` to install them later, or pass
`--skip-app-store` to bypass the prompt.

If the Apple Command Line Tools aren't installed, run `xcode-select --install`
and wait for the installer to finish. Then clone the repo:

```shell
git clone https://github.com/DannySeidel/mac-setup.git "$HOME/.config-files"
```

If you prefer SSH, [add the Mac's public SSH key to GitHub](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/adding-a-new-ssh-key-to-your-github-account)
first and use `git@github.com:DannySeidel/mac-setup.git` as the clone URL.

Run the preflight, then run setup if the check passes:

```shell
/bin/bash "$HOME/.config-files/scripts/mac-setup.sh" --check
/bin/bash "$HOME/.config-files/scripts/mac-setup.sh"
```

Use the Up and Down arrow keys to select **Work** or **Private**, then press
Enter. Choose the same profile both times. Without an interactive terminal,
pass `work` or `private` on standard input. Preflight checks your platform,
Command Line Tools, checkout, profile files, and config paths. It doesn't test
App Store sign-in or package downloads. Fix reported conflicts before continuing.
Full setup runs preflight again before installing any packages.

## After setup

Setup installs the selected core software, links shared and profile configs,
and applies Dock, menu bar, keyboard, and Finder preferences. Finish the steps
that need input from you:

* [ ] **Open a new Zsh terminal** to load the linked shell config and find Homebrew.
* [ ] **Verify your Git profile and signing key.** Follow [Verify your Git profile](#verify-your-git-profile).
  If the matching private key isn't already on the Mac, import it from a secure
  backup before committing. **Save in Keychain** at the passphrase prompt is
  optional and saves the passphrase, not the key.
* [ ] **Grant Karabiner-Elements permissions.** Open its settings and approve the
  requested [macOS permissions](https://karabiner-elements.pqrs.org/docs/getting-started/installation/).
* [ ] **Register local Raycast scripts.** In **Settings > Script Commands > Add
  Script Directory**, add `~/.config-files/raycast/scripts` once. Setup points
  this path to the selected profile. Remove any separately registered profile
  directory to avoid duplicates. [Cloud Sync](https://manual.raycast.com/cloud-sync)
  can restore synced settings, but it doesn't copy local script files.
* [ ] **Finish App Store installs if they were skipped or failed.** Follow
  [Install or retry App Store apps separately](#install-or-retry-app-store-apps-separately).
* [ ] **Restore other app settings as needed.** Setup doesn't import rcmd Classic
  settings, [app settings](app-settings/), or [iTerm settings](iterm/).

### Retry optional Homebrew apps separately

Full setup installs optional Homebrew apps after applying configs. A failed download
(for example, Mactracker in the Private profile) does not stop the App Store step.
To retry only optional Homebrew apps, use your profile (`private` or `work`):

```shell
/bin/bash "$HOME/.config-files/scripts/install-software.sh" --optional private
```

### Install or retry App Store apps separately

Full setup attempts this step after you confirm App Store sign-in. If it was
skipped or failed, check that you're signed into the App Store, then run this with
your profile (`private` or `work`). It installs `mas` and the apps listed in
that profile's `Brewfile.app-store` without rerunning core setup.

```shell
/bin/bash "$HOME/.config-files/scripts/install-software.sh" --app-store private
```

If an app fails to download, fix the reported error and rerun the same command.

## Verify your Git profile

The active profile sets the default Git email and GPG signing fingerprint for
**all repos under the macOS user account**, regardless of folder. Check the
symlinks, then run the Git commands from inside a repository to see the settings
that actually apply there:

```shell
ls -ld "$HOME/.gitconfig" "$HOME/.gitconfig-profile"
git config --show-scope --show-origin --get user.email
git config --show-scope --show-origin --get user.signingkey
git config --show-scope --show-origin --get commit.gpgsign
```

`~/.gitconfig` should point to `~/.config-files/git/.gitconfig`, and
`~/.gitconfig-profile` should point to the [Work](work/git/.gitconfig) or
[Private](private/git/.gitconfig) config in the checkout. The email and fingerprint
should match that file, and `commit.gpgsign` should be `true`.

| Symptom | What to check |
| --- | --- |
| The profile link is missing or points to the wrong profile | Select the intended profile with `--config-only`. If switching profiles, [move aside the old links first](#switch-profiles). |
| The link is correct but a repo shows the wrong email or key | If the setting has `local` scope, the repo overrides the device default. Review its `.git/config` and remove an outdated override if it isn't intentional. |
| The fingerprint is correct but GPG reports `No secret key` | Import the matching private key into GnuPG on this Mac from a secure backup. The repo contains fingerprints, not private keys. |

When Git reports the right fingerprint, test signing without making a commit:

```shell
printf 'Signing test\n' | gpg --local-user "$(git config --get user.signingkey)" --clearsign
```

## Update an existing Mac

```shell
git -C "$HOME/.config-files" pull --ff-only
```

If the right profile is already linked, pulling is enough to pick up changes to
its Git config. To install newly added core packages without reapplying settings,
rerun `install-software.sh` with your profile. For other bundles, use `--optional`
or `--app-store` before the profile. To reapply settings without
installing software, run `mac-setup.sh --config-only` and choose the same profile.
It checks for config conflicts and configures the GPG prompt only if `gpgconf`
and `pinentry-mac` are already on `PATH`.

### Switch profiles

Move aside the existing `~/.gitconfig-profile` and
`~/.config-files/raycast/scripts` symlinks, then run `--config-only` and select
the new profile. Setup keeps correct links and refuses to replace conflicting
files or links. Switching doesn't uninstall packages from the previous profile
or import the new profile's GPG private key.

### Upgrade packages and clean up separately

Use the Brewfile for the profile you want to upgrade:

```shell
brew bundle upgrade --file "$HOME/.config-files/private/Brewfile"
```

To upgrade a different bundle, use `Brewfile.optional` or `Brewfile.app-store`
instead. Cleanup applies globally to Homebrew, not just to one profile. Preview it first:

```shell
brew cleanup --dry-run
brew cleanup
```

Use `brew cleanup --prune=all` only if you intend to purge the download cache.

## Everyday tools and settings

### Convert images with `ft`

From the folder containing the images, preview the conversion and then run it:

```shell
cd "/path/to/images"
ft --dry-run png jpg
ft png jpg
```

The [`ft` alias](aliases/zsh_aliases) runs the [file conversion helper](automations/change-filetype.sh)
against files in the current folder, not in subfolders. It converts one source
extension at a time, accepts extensions with or without a leading dot, keeps
originals, and skips existing destinations. It continues through failures and
exits nonzero if any conversion fails. Conversions require ImageMagick (`magick`),
listed in the [Private Brewfile](private/Brewfile) but not the Work Brewfile.
Previews don't require ImageMagick.

### Terminal, keyboard, and containers

* **Terminal:** Zsh finds Homebrew on `PATH` or in its standard macOS locations
  and loads optional tools such as `rbenv` and `nvm` only if installed.
* **Keyboard:** Setup leaves your enabled keyboard languages and current layout
  unchanged. It sets **Fn/Globe** to switch between your existing input sources
  and disables Spotlight's **Command-Space** shortcut without assigning one in
  Raycast. Log out and back in if macOS hasn't picked up the new settings.
* **Accent menu:** In an app that supports it, hold a letter such as `a` or `o`
  to see its variants instead of repeating the letter. Quit and reopen apps that
  haven't picked up the change.
* **Karabiner:** The shared config uses an ANSI virtual keyboard. Tap Caps Lock
  for Escape, hold it with another key for Control, and press Escape for Caps Lock.
* **Containers:** Run `colima start` before using Docker. Both profiles install
  Colima and the Docker CLI, not Docker Desktop.

## What full setup does

1. Prompts for a profile and checks the platform, Command Line Tools, and config
   paths. If it opens Apple's tools installer, finish installation and rerun setup.
2. Links `~/.config/karabiner` before installing packages so the Karabiner service
   can't create a competing default directory. Finds or installs Homebrew and
   installs missing formulae and core casks, including Zed and Neovim. Skips
   routine upgrades and cache cleanup, though Homebrew may upgrade a dependency
   needed by a new package. Installs NvChad only when no Neovim config exists.
3. Links the remaining Zsh, Powerlevel10k, Vim/Neovim, Zed, and Git configs, along
   with the selected Git profile and Raycast commands.
4. Applies [menu bar](scripts/configure-menubar.sh),
   [keyboard](scripts/configure-keyboard.sh), and [Finder](scripts/configure-finder.sh)
   preferences. The built-in menu bar clock is set to 24-hour time with seconds
   (for example, `18:42:07`), without the date, weekday, or AM/PM. Setup leaves
   the system-wide time format unchanged. If macOS still uses 12-hour time in
   the menu bar, turn on **24-hour time** in **System Settings > General > Date & Time**.
   Finder shows the path bar and the status bar (available space), hides the
   sidebar Tags section without deleting tags, and defaults Icon View to Snap to
   Grid. Finder relaunches if running; existing per-folder views can still
   override the default. Configures GnuPG to use `pinentry-mac` and reloads the
   agent. Does not import signing keys.
5. Installs the profile's optional Homebrew apps. If this fails, setup reports it
   and continues to the next step.
6. Waits for you to confirm App Store sign-in, then installs the selected profile's
   App Store apps. Use `--skip-app-store` for unattended setup. If you skip, close
   input without confirming, or the install fails, setup prints the App Store-only
   retry command. A failed install returns a nonzero status; the completed core
   setup stays in place.
7. Applies Dock preferences and the profile's pinned apps after the install
   attempts. `--config-only` applies the layout using apps already installed.

Required setup steps stop on failure. Optional install failures leave core setup
in place and result in a nonzero exit status after the remaining steps run.

Setup announces each major phase before it starts. Software install steps report
when they start and finish or fail, and Homebrew Bundle shows its own output as
it runs. Watch for Homebrew or app installer prompts.

At the end of a setup run that passes preflight, the summary shows which phases
completed, failed, were skipped, or never started. If an optional bundle fails,
copy its `Retry:` command to rerun only that bundle. If a required phase fails,
fix the reported error, then use its retry command and select the same profile.

To rerun just core software installation or config linking, pass the profile explicitly:

```shell
/bin/bash "$HOME/.config-files/scripts/install-software.sh" private
/bin/bash "$HOME/.config-files/scripts/link-config.sh" private
```

## Customize the Dock layout

Edit [`private/dock-apps.txt`](private/dock-apps.txt) or
[`work/dock-apps.txt`](work/dock-apps.txt). List one `.app` bundle path per line,
in left-to-right order after Finder. Paths can be absolute or start with `~/`;
spaces don't need quoting. The Private list starts with the existing Private Mac
pins; the Work list is a starter layout.

Setup replaces the pinned app section, but leaves folders, stacks, recent-app
settings, and installed apps alone. Running apps can still appear separately.
Missing apps are logged and skipped; if none of the listed apps are installed,
existing pins are kept. A list containing only comments or blank lines explicitly
clears the pinned app section. After installing a skipped app, use the Dock-only
command above to apply the list again.

## Customize the menu bar order

The Private profile applies [`private/menubar/positions.txt`](private/menubar/positions.txt);
the Work profile applies [`work/menubar/positions.txt`](work/menubar/positions.txt). Setup
applies the selected list automatically on macOS 27, including with
`--config-only`. Each row is a preferred position in points from the right edge,
a tab, and the macOS item ID. Lower numbers place items farther right. The
Private list reflects the current Private Mac positions. Both lists leave the
clock, Control Center, and menu bar manager controls alone.

To look up IDs on macOS 27, run:

```shell
defaults read "$HOME/Library/Group Containers/com.apple.MenuBar/Library/Preferences/com.apple.MenuBar" TrailingItemPreferredPositions
```

This uses an undocumented macOS preference. If the store is missing or not
readable, setup logs a skip. After signing in to the desktop, rerun the menu
bar-only command if needed. The terminal may need Full Disk Access. Earlier
macOS versions skip the order step and still apply the clock settings.

This sets preferred positions, not visibility: it doesn't launch apps, enable
icons, or move system-anchored items. macOS can adjust placement to fit the
screen, and menu bar managers can apply their own layouts. Applying the list
restarts MenuBarAgent if it's running, so the menu bar may briefly disappear.

## Test setup changes

On macOS with Command Line Tools and Python 3, run this from the checkout:

```shell
python3 tests/test_setup.py -v
```

The tests use disposable homes and stub package installs, network calls,
GnuPG, and GUI commands. They cover both profiles, Git identity selection,
reruns, preflight conflicts, required and optional install failures, phase
summaries and retry commands, terminal startup, and Raycast script links.

For a GUI smoke test, use a clean Mac or a disposable Apple silicon macOS VM
with a desktop session. Run `--check`, then setup. Confirm the Dock and fullscreen
menu bar settings, register the Raycast script directory and check the commands
for the selected profile, and verify that GnuPG uses the graphical passphrase
prompt with a disposable signing key. These checks are not part of the automated
suite.
