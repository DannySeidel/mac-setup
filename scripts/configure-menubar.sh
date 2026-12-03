# /bin/bash

echo "Configuring Menu bar..."
defaults write NSGlobalDomain _HIHideMenuBar -bool false

# hide the Menu bar in the TV app
defaults write com.apple.TV AppleMenuBarVisibleInFullscreen -bool false
if pgrep -x TV >/dev/null; then
    killall TV
fi
