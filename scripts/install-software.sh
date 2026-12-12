#!/bin/bash
set -e

manifest=Brewfile
case "${1:-}" in
    --optional) manifest=Brewfile.optional; shift ;;
    --vscode) manifest=Brewfile.vscode; shift ;;
    --app-store) manifest=Brewfile.app-store; shift ;;
esac
case "$#:${1:-}" in
    1:work|1:private) profile=$1 ;;
    *) echo "Usage: install-software.sh [--optional|--vscode|--app-store] <work|private>" >&2; exit 1 ;;
esac

find_brew() {
    local candidate
    if command -v brew; then
        return
    fi
    for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [[ -x "$candidate" ]]; then
            printf '%s\n' "$candidate"
            return
        fi
    done
    return 1
}

install_homebrew() (
    installer=$(mktemp)
    trap 'rm -f "$installer"' EXIT
    curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"
    /bin/bash "$installer"
)

brewfile="$HOME/.config-files/$profile/$manifest"
if [[ ! -f "$brewfile" || ! -r "$brewfile" ]]; then
    echo "Missing or unreadable Brewfile: $brewfile" >&2
    exit 1
fi

if ! brew_bin=$(find_brew); then
    echo "Installing Homebrew..."
    install_homebrew
    if ! brew_bin=$(find_brew); then
        echo "Homebrew was not found on PATH or in its default locations after installation." >&2
        exit 1
    fi
fi
brew_prefix=$("$brew_bin" --prefix)
export PATH="$brew_prefix/bin:$brew_prefix/sbin:$PATH"

echo "Installing missing packages from $profile/$manifest..."
HOMEBREW_NO_INSTALL_CLEANUP=1 "$brew_bin" bundle install --no-upgrade --file "$brewfile"

if [[ "$manifest" == Brewfile ]]; then
    nvim_config="$HOME/.config/nvim"
    if [[ ! -e "$nvim_config" && ! -L "$nvim_config" ]]; then
        echo "Installing NvChad..."
        mkdir -p "$HOME/.config"
        git clone https://github.com/NvChad/starter "$nvim_config"
    else
        echo "Keeping existing Neovim config at $nvim_config."
    fi
fi

