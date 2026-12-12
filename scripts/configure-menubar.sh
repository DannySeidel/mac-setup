#!/bin/bash
set -e

echo "Configuring Menu bar..."
defaults write NSGlobalDomain _HIHideMenuBar -bool false

# hide the Menu bar in the TV app
defaults write com.apple.TV AppleMenuBarVisibleInFullscreen -bool false
if pgrep -x TV >/dev/null; then
    killall TV
fi

echo "Configuring the menu bar clock (24-hour time with seconds)..."
clock_domain=com.apple.menuextra.clock
defaults write "$clock_domain" IsAnalog -bool false
defaults write "$clock_domain" Show24Hour -bool true
defaults write "$clock_domain" ShowSeconds -bool true
defaults write "$clock_domain" ShowAMPM -bool false
defaults write "$clock_domain" FlashDateSeparators -bool false
defaults write "$clock_domain" ShowDayOfWeek -bool false
# ShowDate: 0 = When Space Allows, 1 = Always, 2 = Never.
defaults write "$clock_domain" ShowDate -int 2

# Reload the clock settings in the current user's menu bar.
if pgrep -U "$UID" -x ControlCenter >/dev/null; then
    killall ControlCenter
fi
