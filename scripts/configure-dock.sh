#!/bin/bash
set -e

mode=apply
if [[ ${1:-} == --check ]]; then
    mode=check
    shift
fi
case "$#:${1:-}:$mode" in
    0::apply) ;;
    1:work:*|1:private:*)
        repo_dir=$(cd "$(dirname "$0")/.." && pwd)
        list="$repo_dir/$1/dock-apps.txt"
        if [[ ! -f "$list" || ! -r "$list" ]]; then
            printf 'Missing or unreadable Dock app list: %s\n' "$list" >&2
            exit 1
        fi
        ;;
    *) echo 'Usage: configure-dock.sh [--check] <work|private>' >&2; exit 2 ;;
esac

apps=()
if [[ -n ${list:-} ]]; then
    while IFS= read -r app || [[ -n "$app" ]]; do
        case "$app" in
            ''|\#*) continue ;;
            '~/'*.app) app="$HOME/${app:2}" ;;
            /*.app) ;;
            *) printf 'Expected an absolute or ~/ app bundle path in %s: %s\n' "$list" "$app" >&2; exit 1 ;;
        esac
        for existing in "${apps[@]}"; do
            if [[ "$existing" == "$app" ]]; then
                printf 'Duplicate Dock app in %s: %s\n' "$list" "$app" >&2
                exit 1
            fi
        done
        apps+=("$app")
    done < "$list"
fi
[[ "$mode" == apply ]] || exit 0

echo "Setting Dock config..."
defaults write com.apple.dock mineffect scale
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock tilesize -integer 48
defaults write com.apple.dock largesize -float 64
defaults write com.apple.dock launchanim -bool false
defaults write com.apple.dock autohide-delay -float 3

if [[ -n ${list:-} ]]; then
    echo "Applying pinned Dock apps for $1..."
    tiles=()
    for app in "${apps[@]}"; do
        if [[ ! -d "$app" ]]; then
            printf 'Skipping Dock app not installed: %s\n' "$app" >&2
            continue
        fi
        # Escape the path for the typed XML property list. URL type 0 is a filesystem path.
        escaped=$(printf '%s' "$app" | sed -e 's/\&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
        tiles+=("<dict><key>tile-type</key><string>file-tile</string><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>$escaped</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>")
    done
    if (( ${#apps[@]} == 0 || ${#tiles[@]} > 0 )); then
        defaults write com.apple.dock persistent-apps -array "${tiles[@]}"
    else
        echo 'None of the configured Dock apps are installed; keeping existing pins.' >&2
    fi
fi

if pgrep -U "$UID" -x Dock >/dev/null; then
    killall Dock
fi

