#!/bin/bash
set -e

echo "Enabling the press-and-hold accent menu..."
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool true

echo "Disabling the Spotlight keyboard shortcut..."
osascript -l JavaScript <<'JXA'
ObjC.import('Foundation');

// Keep other shortcuts and retain any customized binding for Spotlight.
const prefs = $.NSUserDefaults.alloc.initWithSuiteName('com.apple.symbolichotkeys');
const shortcuts = ObjC.deepUnwrap(prefs.dictionaryForKey('AppleSymbolicHotKeys')) || {};
const spotlight = shortcuts['64'] || {value: {type: 'standard', parameters: [32, 49, 1048576]}};
if (spotlight.enabled !== false) {
    spotlight.enabled = false;
    shortcuts['64'] = spotlight;
    prefs.setObjectForKey($(shortcuts), 'AppleSymbolicHotKeys');
    if (!prefs.synchronize) throw new Error('Could not save the Spotlight shortcut preference.');
}
JXA

echo "Setting Fn/Globe to change input source..."
defaults write com.apple.HIToolbox AppleFnUsageType -int 1
