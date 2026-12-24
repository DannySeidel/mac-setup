#!/bin/bash
set -e

check_only=false
profile=work
case "$#" in
    0) ;;
    1)
        case "$1" in
            --check) check_only=true ;;
            work|private) profile=$1 ;;
            *) echo 'Usage: configure-menubar-order.sh [--check] [work|private]' >&2; exit 2 ;;
        esac ;;
    2)
        if [[ "$1" == --check && ( "$2" == work || "$2" == private ) ]]; then
            check_only=true
            profile=$2
        elif [[ ( "$1" == work || "$1" == private ) && "$2" == --check ]]; then
            profile=$1
            check_only=true
        else
            echo 'Usage: configure-menubar-order.sh [--check] [work|private]' >&2
            exit 2
        fi ;;
    *) echo 'Usage: configure-menubar-order.sh [--check] [work|private]' >&2; exit 2 ;;
esac
repo_dir=$(cd "$(dirname "$0")/.." && pwd)
layout="$repo_dir/work/menubar/positions.txt"
if [[ "$profile" == private ]]; then
    layout="$repo_dir/private/menubar/positions.txt"
fi
if [[ ! -f "$layout" || ! -r "$layout" ]]; then
    printf 'Missing or unreadable menu bar layout: %s\n' "$layout" >&2
    exit 1
fi

positions=()
while IFS= read -r line || [[ -n "$line" ]]; do
    case "$line" in ''|\#*) continue ;; esac
    position=${line%%$'\t'*}
    item=${line#*$'\t'}
    if [[ ! "$position" =~ ^[0-9]+([.][0-9]+)?$ ||
          ! "$item" =~ ^(module|status):[A-Za-z0-9_./:-]+$ ]]; then
        printf 'Expected a numeric position, tab, and menu bar item ID in %s: %s\n' "$layout" "$line" >&2
        exit 1
    fi
    for (( i=0; i<${#positions[@]}; i+=2 )); do
        if [[ "${positions[i]}" == "$item" ]]; then
            printf 'Duplicate menu bar item in %s: %s\n' "$layout" "$item" >&2
            exit 1
        fi
    done
    positions+=("$item" "<real>$position</real>")
done < "$layout"
if [[ "$check_only" == true ]] || (( ${#positions[@]} == 0 )); then
    exit 0
fi

version=$(sw_vers -productVersion)
case "$version" in
    27|27.*) ;;
    *) printf 'Skipping menu bar order: this preference layout is only supported on macOS 27 (found %s).\n' "$version"; exit 0 ;;
esac

# This private store is maintained by MenuBarAgent. Update only the configured
# entries through defaults, not by overwriting the live plist.
domain="$HOME/Library/Group Containers/com.apple.MenuBar/Library/Preferences/com.apple.MenuBar"
key=TrailingItemPreferredPositions
if [[ ! -r "$domain.plist" ]] || ! type=$(LC_ALL=C defaults read-type "$domain" "$key" 2>/dev/null); then
    echo 'Skipping menu bar order: the macOS 27 position store is missing, uninitialized, or inaccessible.' >&2
    echo 'Rerun the menu bar order script after logging in to the desktop, from a terminal with access to this store (Full Disk Access may be required).' >&2
    exit 0
fi
if [[ "$type" != 'Type is dictionary' ]]; then
    echo 'Skipping menu bar order: macOS is using an unexpected preference type.' >&2
    exit 0
fi

echo 'Applying preferred menu bar positions...'
defaults write "$domain" "$key" -dict-add "${positions[@]}"
if pgrep -U "$UID" -x MenuBarAgent >/dev/null; then
    killall MenuBarAgent
fi
