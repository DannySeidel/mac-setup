#!/bin/bash
set -e

check_only=false
karabiner_only=false
case "${1:-}" in
    --check) check_only=true; shift ;;
    --karabiner-only) karabiner_only=true; shift ;;
esac
case "$#:${1:-}" in
    1:work|1:private) profile=$1 ;;
    *) echo "Usage: link-config.sh [--check|--karabiner-only] <work|private>" >&2; exit 1 ;;
esac

check_link() {
    local source=$1 destination=$2 allow_identical=${3:-false} parent
    if [[ ! -e "$source" ]]; then
        echo "Missing configuration source: $source" >&2
        return 1
    fi
    if [[ -L "$destination" && "$destination" -ef "$source" ]]; then
        return
    fi
    if [[ "$allow_identical" == true && -f "$destination" && ! -L "$destination" ]] && cmp -s "$source" "$destination"; then
        return
    fi
    if [[ -e "$destination" || -L "$destination" ]]; then
        echo "Not replacing existing configuration: $destination" >&2
        return 1
    fi
    parent=$(dirname "$destination")
    while [[ ! -d "$parent" ]]; do
        if [[ -e "$parent" || -L "$parent" ]]; then
            echo "Cannot link $destination: parent path is not a directory: $parent" >&2
            return 1
        fi
        parent=$(dirname "$parent")
    done
    if [[ ! -w "$parent" || ! -x "$parent" ]]; then
        echo "Cannot link $destination: parent directory is not writable: $parent" >&2
        return 1
    fi
}

failed=0
link_config() {
    local source="$HOME/.config-files/$1" destination="$HOME/$2" allow_identical=${3:-false} link_temp
    if ! check_link "$source" "$destination" "$allow_identical"; then
        if [[ "$check_only" == true ]]; then
            failed=1
            return 0
        fi
        return 1
    fi
    if [[ "$check_only" == true || ( -L "$destination" && "$destination" -ef "$source" ) ]]; then
        return 0
    fi
    if [[ "$allow_identical" == true && -f "$destination" && ! -L "$destination" ]] && cmp -s "$source" "$destination"; then
        link_temp="$destination.config-files-link.$$"
        ln -sh "$source" "$link_temp"
        mv -f "$link_temp" "$destination"
        return 0
    fi
    mkdir -p "$(dirname "$destination")"
    ln -sh "$source" "$destination"
}

link_karabiner() {
    link_config karabiner .config/karabiner
}

if [[ "$karabiner_only" == true ]]; then
    echo "Linking Karabiner config..."
    link_karabiner
    exit 0
fi

if [[ "$check_only" == false ]]; then
    echo "Linking config files..."
fi
link_config .vimrc .vimrc
link_config .p10k.zsh .p10k.zsh
link_config .zshrc .zshrc
link_config .hushlogin .hushlogin

link_config zed/settings.json .config/zed/settings.json true

link_config git/.gitconfig .gitconfig
link_config "$profile/git/.gitconfig" .gitconfig-profile

link_karabiner
link_config "$profile/raycast/scripts" .config-files/raycast/scripts

exit "$failed"

