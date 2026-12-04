#!/bin/bash
set -e

case "$#:${1:-}" in
    0:) mode=full ;;
    1:--check) mode=check ;;
    1:--config-only) mode=config-only ;;
    *) echo "Usage: mac-setup.sh [--check|--config-only]" >&2; exit 1 ;;
esac

draw_profile_menu() {
    if [[ "$1" == work ]]; then
        printf '> Work\n  Private\n' >&2
    else
        printf '  Work\n> Private\n' >&2
    fi
}

choose_profile() (
    local key sequence= terminal_state
    if [[ -t 0 && -t 2 && ${TERM:-dumb} != dumb ]]; then
        terminal_state=$(stty -g) || return 1
        trap 'stty "$terminal_state"' EXIT
        trap 'exit 130' INT
        stty -icanon -echo min 1 time 0 || return 1
        printf 'Set up this Mac (Up/Down to select, Enter to confirm):\n' >&2
        profile=work
        draw_profile_menu "$profile"
        while IFS= read -rn1 key; do
            case "$key" in
                ''|$'\r') printf '%s\n' "$profile"; return 0 ;;
                $'\004') return 1 ;;
                $'\e') sequence=$key; continue ;;
            esac
            case "$sequence$key" in
                $'\e['|$'\eO') sequence+=$key; continue ;;
                $'\e[A'|$'\eOA') profile=work ;;
                $'\e[B'|$'\eOB') profile=private ;;
                *) sequence=; continue ;;
            esac
            sequence=
            printf '\033[2A' >&2
            draw_profile_menu "$profile"
        done
        return 1
    fi

    while :; do
        printf 'Set up this Mac for work or private? [work/private] ' >&2
        IFS= read -r profile || return 1
        case "$profile" in
            work|private) printf '%s\n' "$profile"; return 0 ;;
            *) echo "Enter work or private." >&2 ;;
        esac
    done
)

profile=$(choose_profile) || {
    status=$?
    printf '\nNo setup profile selected.\n' >&2
    exit "$status"
}

printf 'Setup profile: %s\n' "$profile"

if [[ $(uname -s) != Darwin ]]; then
    echo "Setup requires macOS." >&2
    exit 1
fi

repo_dir="$HOME/.config-files"

prepare_install() {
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
        if [[ "$mode" == check ]]; then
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

    if [[ ! -e "$repo_dir" && ! -L "$repo_dir" ]]; then
        if [[ "$mode" == check ]]; then
            echo "No checkout at $repo_dir. Clone the repo there before running --check." >&2
            exit 1
        fi
        echo "Cloning config files..."
        git clone git@github.com:DannySeidel/mac-setup.git "$repo_dir"
    elif ! repo_state=$(git -C "$repo_dir" rev-parse --is-inside-work-tree --show-prefix) || [[ "$repo_state" != true ]]; then
        echo "Expected a Git checkout at $repo_dir. Move the existing path aside before rerunning setup." >&2
        exit 1
    fi
}

gpg_options=()
if [[ "$mode" == config-only ]]; then
    if [[ ! -d "$repo_dir" ]]; then
        echo "No local copy at $repo_dir. Place the repo there before running --config-only." >&2
        exit 1
    fi
    gpg_options=(--if-installed)
else
    prepare_install
fi

echo "Checking setup prerequisites and config paths..."
failed=0
setup_scripts=(configure-dock configure-menubar configure-keyboard)
required_scripts=(link-config "${setup_scripts[@]}" configure-gpg)
if [[ "$mode" != config-only ]]; then
    required_scripts+=(install-software)
    brewfile="$repo_dir/$profile/Brewfile"
    if [[ ! -f "$brewfile" || ! -r "$brewfile" ]]; then
        echo "Missing or unreadable Brewfile: $brewfile" >&2
        failed=1
    fi
fi

for script in "${required_scripts[@]}"; do
    if [[ ! -f "$repo_dir/scripts/$script.sh" || ! -r "$repo_dir/scripts/$script.sh" ]]; then
        echo "Missing or unreadable setup script: $repo_dir/scripts/$script.sh" >&2
        failed=1
    fi
done

if [[ -f "$repo_dir/scripts/link-config.sh" && -r "$repo_dir/scripts/link-config.sh" ]]; then
    /bin/bash "$repo_dir/scripts/link-config.sh" --check "$profile" || failed=1
fi
if [[ -f "$repo_dir/scripts/configure-gpg.sh" && -r "$repo_dir/scripts/configure-gpg.sh" ]]; then
    /bin/bash "$repo_dir/scripts/configure-gpg.sh" --check "${gpg_options[@]}" || failed=1
fi
if (( failed )); then
    echo "Preflight found problems. No packages or configs were changed." >&2
    exit 1
fi
if [[ "$mode" == check ]]; then
    echo "Preflight passed. No changes were made."
    exit 0
fi

if [[ "$mode" == full ]]; then
    # Karabiner's background service can create its config directory during installation.
    /bin/bash -e "$repo_dir/scripts/link-config.sh" --karabiner-only "$profile"

    # Source the installer so later steps inherit the Homebrew PATH.
    source "$repo_dir/scripts/install-software.sh" "$profile"
fi
/bin/bash -e "$repo_dir/scripts/link-config.sh" "$profile"
for script in "${setup_scripts[@]}"; do
    /bin/bash -e "$repo_dir/scripts/$script.sh"
done
/bin/bash -e "$repo_dir/scripts/configure-gpg.sh" "${gpg_options[@]}"

if [[ "$mode" == config-only ]]; then
    printf '\nConfig setup complete. Software installation was skipped.\n'
    exit 0
fi

printf '\nCore setup complete. Mac App Store apps in %s were deferred.\n' "$profile/Brewfile.app-store"
printf 'After signing into the App Store, install them with:\n  /bin/bash %q --app-store %s\n' \
    "$repo_dir/scripts/install-software.sh" "$profile"
