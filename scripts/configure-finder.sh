#!/bin/bash
set -e

printf 'Configuring Finder defaults...\n'
domain=com.apple.finder

# Merge the icon arrangement into the existing view settings instead of
# replacing the Finder preferences or touching any folder's .DS_Store.
plist=$(mktemp)
trap 'rm -f "$plist"' EXIT
defaults export "$domain" - > "$plist"
grid_key=:StandardViewSettings:IconViewSettings:arrangeBy
if ! /usr/libexec/PlistBuddy -c "Set $grid_key grid" "$plist" 2>/dev/null; then
    /usr/libexec/PlistBuddy -c "Add $grid_key string grid" "$plist"
fi
view_settings=$(plutil -extract StandardViewSettings xml1 -o - "$plist")

defaults write "$domain" StandardViewSettings "$view_settings"
defaults write "$domain" ShowPathbar -bool true
defaults write "$domain" ShowStatusBar -bool true
defaults write "$domain" ShowRecentTags -bool false

# Reload the preferences if Finder is already running for this user.
if pgrep -U "$UID" -x Finder >/dev/null; then
    killall Finder
fi
