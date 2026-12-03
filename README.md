# Mac-Setup

![Mac OS](https://img.shields.io/badge/mac%20os-000000?style=for-the-badge&logo=macos&logoColor=F0F0F0)
![Shell Script](https://img.shields.io/badge/shell_script-%23121011.svg?style=for-the-badge&logo=gnu-bash&logoColor=white)
![Ruby](https://img.shields.io/badge/ruby-%23CC342D.svg?style=for-the-badge&logo=ruby&logoColor=white)

This repo contains my config files for setting up a new Mac.

## Setup
To run all listed steps, download and execute the `mac-setup.sh` file with:
```shell
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/DannySeidel/mac-setup/main/scripts/mac-setup.sh)"
```

At the first prompt, enter `work` or `private`. Setup uses that directory's
Brewfile, Git identity, and Raycast scripts. Edit `work/Brewfile` or
`private/Brewfile` to change the packages for that profile.

Note that SSH is used to clone the repo. That means you should have set up a SSH key for github, otherwise it will not work.

If you haven't set up a SSH key yet, you can do so following the instructions under this link: [Generating a SSH Key](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/generating-a-new-ssh-key-and-adding-it-to-the-ssh-agent)

If you don't want to use a SSH key, consider using HTTPS for cloning the repo.

If setup opens the Command Line Tools installer, finish the installation and
rerun setup. It reuses an existing `~/.config-files` checkout and stops at the
first failed step instead of continuing with a partial setup.

## Steps

### 1. Install Apple Command Line Tools:
```shell
xcode-select --install
```

### 2. Clone this git Repo:
```shell
git clone git@github.com:DannySeidel/mac-setup.git ~/.config-files
```

### 3. Run setup scripts:

`bash ~/.config-files/scripts/mac-setup.sh` runs these steps in order:

`install-software.sh` finds or installs Homebrew, runs the selected profile's
Brewfile, installs NvChad if there is no existing Neovim config, and cleans the
Homebrew cache. Setup makes Homebrew available to later steps in the same run
without requiring a new terminal.

Both profiles install Colima and the Docker CLI instead of Docker Desktop.
Run `colima start` before using Docker. The private profile also installs
Ardia, which requires Apple silicon and macOS 14 (Sonoma) or later.

`link-config.sh` links shared terminal, VS Code, Git, and Karabiner configs and
sets the selected email and signing key as Git's defaults. It creates missing
parent directories and keeps correct links. If a destination already has
another file or link, move it aside before rerunning setup. Git still needs the
matching private signing key imported separately.

To run either script directly, pass the profile explicitly, for example
`bash ~/.config-files/scripts/install-software.sh work` or
`bash ~/.config-files/scripts/link-config.sh private`.

`bash ~/.config-files/scripts/configure-dock.sh` to configure the Dock to my preferences:

`configure-dock.sh` looks like this:
```shell
# Set the scale effect for `Command + M`
defaults write com.apple.dock mineffect scale

# Set the Dock to hide automatically
defaults write com.apple.dock autohide -bool true

# Set the icon size to 48
defaults write com.apple.dock tilesize -integer 48

# Set the hover icon size to 64
defaults write com.apple.dock largesize -float 64

# Disable the Dock animation
defaults write com.apple.dock launchanim -bool false

# Delay the Dock appearance by 3 seconds
defaults write com.apple.dock autohide-delay -float 3

# Restart the Dock
killall Dock
```

`bash ~/.config-files/scripts/configure-menubar.sh` to configure the Menu bar to my preferences:

`configure-menubar.sh` looks like this:

```shell
# Always show the Menu bar in full screen (may require logout or restart)
echo "Configuring Menu bar..."
defaults write NSGlobalDomain _HIHideMenuBar -bool false

# hide the Menu bar in the TV app
defaults write com.apple.TV AppleMenuBarVisibleInFullscreen -bool false
if pgrep -x TV >/dev/null; then
    killall TV
fi
```

`bash ~/.config-files/scripts/configure-gpg.sh` to configure the GnuPG agent
after installing the Brewfile contents. The script sets `pinentry-program` in
the active GnuPG home (`~/.gnupg` by default), keeps other agent settings, and
reloads the agent. If `gpg-agent.conf` is a symlink, update its target manually
instead.

On the next GPG passphrase prompt, select **Save in Keychain** if you want macOS
to remember the passphrase. The script does not enable this automatically.

### Raycast script commands

After setup, open **Raycast Settings → Script Commands → Add Script Directory**
and select `~/.config-files/raycast/scripts`. Add only that folder. Setup creates
it as a symlink to the selected profile's `raycast/scripts` directory. Both
profiles include the QR code command; only `work` includes the browser URL and
admin shortcuts. If you previously added the work scripts directory separately,
remove that registration to avoid duplicates.

### Other manual imports

The app-settings exports, iTerm settings, Raycast export, and file conversion
helper are shared and are not applied by setup.
