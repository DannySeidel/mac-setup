#!/bin/bash
set -e

echo "Enabling the press-and-hold accent menu..."
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool true

echo "Setting U.S. International - PC and German keyboard layouts..."
osascript -l JavaScript <<'JXA'
ObjC.import('Carbon');
ObjC.import('Foundation');
ObjC.bindFunction('TISCreateInputSourceList', ['id', ['id', 'bool']]);
ObjC.bindFunction('TISGetInputSourceProperty', ['id', ['id', 'id']]);
ObjC.bindFunction('TISCopyCurrentKeyboardInputSource', ['id', []]);
ObjC.bindFunction('TISEnableInputSource', ['int', ['id']]);
ObjC.bindFunction('TISSelectInputSource', ['int', ['id']]);
ObjC.bindFunction('TISDisableInputSource', ['int', ['id']]);

const primary = 'com.apple.keylayout.USInternational-PC';
const secondary = 'com.apple.keylayout.German';

function sourceID(source) {
    return ObjC.unwrap($.TISGetInputSourceProperty(source, $('TISPropertyInputSourceID')));
}

function keyboardSources(includeDisabled) {
    const filter = $({TISPropertyInputSourceType: 'TISTypeKeyboardLayout'});
    const list = $.TISCreateInputSourceList(filter, includeDisabled);
    if (list.isNil()) throw new Error('Could not list macOS keyboard input sources.');
    const sources = {};
    for (let i = 0; i < list.count; i++) {
        const source = list.objectAtIndex(i);
        sources[sourceID(source)] = source;
    }
    return sources;
}

function checkStatus(status, action, id) {
    if (status !== 0) throw new Error('Could not ' + action + ' ' + id + ' (macOS status ' + status + ').');
}

const enabled = keyboardSources(false);
const available = keyboardSources(true);
for (const id of [primary, secondary]) {
    if (!available[id]) throw new Error('Keyboard layout unavailable: ' + id);
}
for (const id of [primary, secondary]) {
    if (!enabled[id]) checkStatus($.TISEnableInputSource(available[id]), 'enable', id);
}
if (sourceID($.TISCopyCurrentKeyboardInputSource()) !== primary) {
    checkStatus($.TISSelectInputSource(available[primary]), 'select', primary);
}
for (const id of Object.keys(enabled)) {
    if (id !== primary && id !== secondary) {
        checkStatus($.TISDisableInputSource(enabled[id]), 'disable', id);
    }
    const configured = keyboardSources(false);
    if (!configured[primary] || !configured[secondary] || Object.keys(configured).length !== 2 ||
        sourceID($.TISCopyCurrentKeyboardInputSource()) !== primary) {
        throw new Error('macOS did not apply the requested keyboard layouts. Check System Settings > Keyboard > Text Input.');
    }
}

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
