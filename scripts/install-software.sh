#!/bin/bash
set -e

manifest=Brewfile
case "${1:-}" in
    --optional) manifest=Brewfile.optional; shift ;;
    --app-store) manifest=Brewfile.app-store; shift ;;
esac
case "$#:${1:-}" in
    1:work|1:private) profile=$1 ;;
    *) echo "Usage: install-software.sh [--optional|--app-store] <work|private>" >&2; exit 1 ;;
esac

run_install_step() {
    local label=$1 started=$SECONDS status=0
    shift
    printf '[install] %s...\n' "$label" >&2

    # Keep the installer in the foreground with its original stdin and output.
    "$@" || status=$?
    if (( status == 0 )); then
        printf '[install] Finished: %s (%ds)\n' "$label" "$((SECONDS - started))" >&2
    else
        printf '[install] Failed: %s (exit %d, %ds)\n' "$label" "$status" "$((SECONDS - started))" >&2
    fi
    return "$status"
}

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
    run_install_step 'Downloading the Homebrew installer' \
        curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"
    run_install_step 'Installing Homebrew (watch for administrator prompts)' /bin/bash "$installer"
)

brewfile="$HOME/.config-files/$profile/$manifest"
if [[ ! -f "$brewfile" || ! -r "$brewfile" ]]; then
    echo "Missing or unreadable Brewfile: $brewfile" >&2
    exit 1
fi

printf '[install] Checking for Homebrew...\n' >&2
if ! brew_bin=$(find_brew); then
    install_homebrew
    if ! brew_bin=$(find_brew); then
        echo "Homebrew was not found on PATH or in its default locations after installation." >&2
        exit 1
    fi
fi
brew_prefix=$("$brew_bin" --prefix)
export PATH="$brew_prefix/bin:$brew_prefix/sbin:$PATH"

# Verbose mode lets Bundle display its package commands' output as they run.
run_install_step "Installing packages from $profile/$manifest" \
    env HOMEBREW_NO_INSTALL_CLEANUP=1 "$brew_bin" bundle install --verbose --no-upgrade --file "$brewfile"

if [[ "$manifest" == Brewfile ]]; then
    nvim_config="$HOME/.config/nvim"
    if [[ ! -e "$nvim_config" && ! -L "$nvim_config" ]]; then
        mkdir -p "$HOME/.config"
        run_install_step 'Installing NvChad' git clone https://github.com/NvChad/starter "$nvim_config"
    else
        echo "Keeping existing Neovim config at $nvim_config."
    fi
fi

