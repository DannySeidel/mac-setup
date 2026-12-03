#!/bin/bash
set -e

while :; do
    printf 'Set up this Mac for work or private? [work/private] ' >&2
    if ! IFS= read -r profile; then
        printf '\nNo setup profile selected.\n' >&2
        exit 1
    fi
    case "$profile" in
        work|private) break ;;
        *) echo "Enter work or private." >&2 ;;
    esac
done

if ! xcode-select -p >/dev/null 2>&1; then
    echo "Finish installing the Command Line Tools in the macOS dialog, then rerun setup." >&2
    xcode-select --install
    exit 1
fi
if ! xcrun --find clang >/dev/null; then
    echo "The selected developer tools are not ready. Fix the Command Line Tools installation and rerun setup." >&2
    exit 1
fi

repo_dir="$HOME/.config-files"
if [[ ! -e "$repo_dir" && ! -L "$repo_dir" ]]; then
    echo "Cloning config files..."
    git clone git@github.com:DannySeidel/mac-setup.git "$repo_dir"
elif ! repo_prefix=$(git -C "$repo_dir" rev-parse --show-prefix) || [[ -n "$repo_prefix" ]]; then
    echo "Expected a Git checkout at $repo_dir. Move the existing path aside before rerunning setup." >&2
    exit 1
fi

setup_scripts=(configure-dock configure-menubar configure-gpg)
for script in install-software link-config "${setup_scripts[@]}"; do
    if [[ ! -f "$repo_dir/scripts/$script.sh" || ! -r "$repo_dir/scripts/$script.sh" ]]; then
        echo "Missing or unreadable setup script: $repo_dir/scripts/$script.sh" >&2
        exit 1
    fi
done

# Source the installer so later steps inherit the Homebrew PATH.
source "$repo_dir/scripts/install-software.sh" "$profile"
/bin/bash -e "$repo_dir/scripts/link-config.sh" "$profile"
for script in "${setup_scripts[@]}"; do
    /bin/bash -e "$repo_dir/scripts/$script.sh"
done
