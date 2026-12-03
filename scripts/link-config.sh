#!/bin/bash
set -e

link_config() {
    local source="$HOME/.config-files/$1" destination="$HOME/$2"
    if [[ ! -e "$source" ]]; then
        echo "Missing configuration source: $source" >&2
        return 1
    fi
    if [[ -L "$destination" && "$destination" -ef "$source" ]]; then
        return
    fi
    if [[ -e "$destination" || -L "$destination" ]]; then
        echo "Not replacing existing configuration: $destination" >&2
        return 1
    fi
    mkdir -p "$(dirname "$destination")"
    ln -sh "$source" "$destination"
}

echo "Linking config files..."
link_config .vimrc .vimrc
link_config .p10k.zsh .p10k.zsh
link_config .zshrc .zshrc
link_config .hushlogin .hushlogin

link_config vscode/settings.json "Library/Application Support/Code/User/settings.json"
link_config vscode/keybindings.json "Library/Application Support/Code/User/keybindings.json"

link_config git/.gitconfig .gitconfig
link_config git/.gitconfig-private .gitconfig-private
link_config git/.gitconfig-work .gitconfig-work

link_config karabiner .config/karabiner

