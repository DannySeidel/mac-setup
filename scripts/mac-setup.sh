#!/bin/bash
set -e

case "$#:${1:-}" in
    0:) check_only=false ;;
    1:--check) check_only=true ;;
    *) echo "Usage: mac-setup.sh [--check]" >&2; exit 1 ;;
esac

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

printf 'Setup profile: %s\n' "$profile"

if [[ $(uname -s) != Darwin ]]; then
    echo "Setup requires macOS." >&2
    exit 1
fi

if [[ $(uname -m) != arm64 ]]; then
    echo "Both profiles require Apple silicon for Raycast. Run setup from a native arm64 Terminal." >&2
    exit 1
fi

macos_version=$(sw_vers -productVersion)
macos_major=${macos_version%%.*}
case "$macos_major" in
    ''|*[!0-9]*) echo "Could not determine the macOS version: $macos_version" >&2; exit 1 ;;
esac
if (( 10#$macos_major < 14 )); then
    echo "Setup requires macOS 14 (Sonoma) or later; found $macos_version." >&2
    exit 1
fi
if (( 10#$macos_major == 14 )); then
    echo "Warning: Homebrew officially supports macOS 15 or later; some installs may fail on $macos_version." >&2
fi

if ! xcode-select -p >/dev/null 2>&1; then
    if [[ "$check_only" == true ]]; then
        echo "Command Line Tools are missing. Run xcode-select --install, then rerun the check." >&2
    else
        echo "Finish installing the Command Line Tools in the macOS dialog, then rerun setup." >&2
        xcode-select --install
    fi
    exit 1
fi
if ! xcrun --no-cache --find clang >/dev/null; then
    echo "The selected developer tools are not ready. Fix the Command Line Tools installation and try again." >&2
    exit 1
fi

repo_dir="$HOME/.config-files"
if [[ ! -e "$repo_dir" && ! -L "$repo_dir" ]]; then
    if [[ "$check_only" == true ]]; then
        echo "No checkout at $repo_dir. Clone the repo there before running --check." >&2
        exit 1
    fi
    echo "Cloning config files..."
    git clone git@github.com:DannySeidel/mac-setup.git "$repo_dir"
elif ! repo_state=$(git -C "$repo_dir" rev-parse --is-inside-work-tree --show-prefix) || [[ "$repo_state" != true ]]; then
    echo "Expected a Git checkout at $repo_dir. Move the existing path aside before rerunning setup." >&2
    exit 1
fi

echo "Checking setup prerequisites and config paths..."
failed=0
brewfile="$repo_dir/$profile/Brewfile"
if [[ ! -f "$brewfile" || ! -r "$brewfile" ]]; then
    echo "Missing or unreadable Brewfile: $brewfile" >&2
    failed=1
fi

setup_scripts=(configure-dock configure-menubar configure-gpg)
for script in install-software link-config "${setup_scripts[@]}"; do
    if [[ ! -f "$repo_dir/scripts/$script.sh" || ! -r "$repo_dir/scripts/$script.sh" ]]; then
        echo "Missing or unreadable setup script: $repo_dir/scripts/$script.sh" >&2
        failed=1
    fi
done

if [[ -f "$repo_dir/scripts/link-config.sh" && -r "$repo_dir/scripts/link-config.sh" ]]; then
    /bin/bash "$repo_dir/scripts/link-config.sh" --check "$profile" || failed=1
fi
if [[ -f "$repo_dir/scripts/configure-gpg.sh" && -r "$repo_dir/scripts/configure-gpg.sh" ]]; then
    /bin/bash "$repo_dir/scripts/configure-gpg.sh" --check || failed=1
fi
if (( failed )); then
    echo "Preflight found problems. No packages or configs were changed." >&2
    exit 1
fi
if [[ "$check_only" == true ]]; then
    echo "Preflight passed. No changes were made."
    exit 0
fi

# Karabiner's background service can create its config directory during installation.
/bin/bash -e "$repo_dir/scripts/link-config.sh" --karabiner-only "$profile"

# Source the installer so later steps inherit the Homebrew PATH.
source "$repo_dir/scripts/install-software.sh" "$profile"
/bin/bash -e "$repo_dir/scripts/link-config.sh" "$profile"
for script in "${setup_scripts[@]}"; do
    /bin/bash -e "$repo_dir/scripts/$script.sh"
done

printf '\nCore setup complete. Mac App Store apps in %s were deferred.\n' "$profile/Brewfile.app-store"
printf 'After signing into the App Store, install them with:\n  /bin/bash %q --app-store %s\n' \
    "$repo_dir/scripts/install-software.sh" "$profile"
