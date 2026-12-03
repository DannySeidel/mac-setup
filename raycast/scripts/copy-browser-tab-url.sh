#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title Copy Browser Tab URL
# @raycast.mode compact
# @raycast.description Copies the active tab URL from Chrome, Safari, Edge, or Arc.

exec /usr/bin/osascript -l JavaScript <<'JXA'
ObjC.import('AppKit');
ObjC.import('CoreGraphics');

const raycastID = 'com.raycast.macos';
const browsers = {
    'com.google.Chrome': 'activeTab',
    'com.apple.Safari': 'currentTab',
    'com.microsoft.edgemac': 'activeTab',
    'company.thebrowser.Browser': 'activeTab'
};

function foregroundAppID() {
    const front = $.NSWorkspace.sharedWorkspace.frontmostApplication;
    if (!front.isNil()) {
        const id = ObjC.unwrap(front.bundleIdentifier);
        if (id && id !== raycastID) return id;
    }

    // If Raycast still has focus, find the normal app window directly behind it.
    const options = $.kCGWindowListOptionOnScreenOnly | $.kCGWindowListExcludeDesktopElements;
    const windows = ObjC.castRefToObject($.CGWindowListCopyWindowInfo(options, 0));
    for (let i = 0; i < windows.count; i++) {
        const window = windows.objectAtIndex(i);
        if (ObjC.unwrap(window.objectForKey('kCGWindowLayer')) !== 0) continue;
        const pid = ObjC.unwrap(window.objectForKey('kCGWindowOwnerPID'));
        const app = $.NSRunningApplication.runningApplicationWithProcessIdentifier(pid);
        if (app.isNil() || Number(app.activationPolicy) !== Number($.NSApplicationActivationPolicyRegular)) continue;
        const id = ObjC.unwrap(app.bundleIdentifier);
        if (id && id !== raycastID) return id;
    }
}

function run() {
    const id = foregroundAppID();
    const tabProperty = browsers[id];
    if (!tabProperty) throw Error('Bring a Chrome, Safari, Edge, or Arc tab to the front.');

    const browser = Application(id);
    let url;
    try {
        if (browser.windows.length === 0) throw Error('No browser window is open.');
        url = browser.windows[0][tabProperty].url();
    } catch (error) {
        if (error.errorNumber === -1743) {
            throw Error('Allow Raycast to control your browser in System Settings > Privacy & Security > Automation.');
        }
        if (error.errorNumber === -1728) throw Error('No active browser tab was found.');
        throw error;
    }

    if (typeof url !== 'string' || !url.trim()) throw Error('The active tab has no URL.');

    const clipboard = $.NSPasteboard.generalPasteboard;
    clipboard.clearContents;
    if (!clipboard.setStringForType($(url), $.NSPasteboardTypeString)) {
        throw Error('Could not copy the URL to the clipboard.');
    }
    return 'Copied tab URL';
}
JXA
