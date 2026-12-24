#!/bin/bash
set -e

skip_app_store=false
case "$#:${1:-}:${2:-}" in
    0::) mode=full ;;
    1:--skip-app-store:) mode=full; skip_app_store=true ;;
    1:--check:) mode=check ;;
    2:--check:--skip-app-store|2:--skip-app-store:--check) mode=check; skip_app_store=true ;;
    1:--config-only:) mode=config-only ;;
    *) echo "Usage: mac-setup.sh [[--check] [--skip-app-store] | --config-only]" >&2; exit 1 ;;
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
printf '\n==> Checking setup prerequisites and config paths...\n'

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

failed=0
setup_scripts=(configure-menubar configure-menubar-order configure-keyboard configure-finder)
required_scripts=(link-config "${setup_scripts[@]}" configure-gpg configure-dock)
if [[ "$mode" != config-only ]]; then
    required_scripts+=(install-software)
    manifests=(Brewfile)
    if [[ "$skip_app_store" == false ]]; then
        manifests+=(Brewfile.app-store)
    fi
    for manifest in "${manifests[@]}"; do
        brewfile="$repo_dir/$profile/$manifest"
        if [[ ! -f "$brewfile" || ! -r "$brewfile" ]]; then
            echo "Missing or unreadable Brewfile: $brewfile" >&2
            failed=1
        fi
    done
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
if [[ -f "$repo_dir/scripts/configure-dock.sh" && -r "$repo_dir/scripts/configure-dock.sh" ]]; then
    /bin/bash "$repo_dir/scripts/configure-dock.sh" --check "$profile" || failed=1
fi
if [[ -f "$repo_dir/scripts/configure-menubar-order.sh" && -r "$repo_dir/scripts/configure-menubar-order.sh" ]]; then
    /bin/bash "$repo_dir/scripts/configure-menubar-order.sh" --check "$profile" || failed=1
fi
if (( failed )); then
    echo "Preflight found problems. No packages or configs were changed." >&2
    exit 1
fi
if [[ "$mode" == check ]]; then
    echo "Preflight passed. No changes were made."
    exit 0
fi

core_phase=0 config_phase=1 gpg_phase=2 apps_phase=3 store_phase=4 dock_phase=5
phase_labels=('Core software' 'Configs and macOS preferences' 'GnuPG' 'Optional Homebrew apps' 'Mac App Store apps' 'Dock')
phase_states=('not run' 'not run' 'not run' 'not run' 'not run' 'not run')
phase_retries=()
active_phase=-1
setup_script="$repo_dir/scripts/mac-setup.sh"
software_installer="$repo_dir/scripts/install-software.sh"
printf -v setup_retry '%q ' /bin/bash "$setup_script" "$@"

print_summary() {
    local status=$1 phase
    if (( status != 0 && active_phase >= 0 )); then
        phase_states[active_phase]="failed (exit $status)"
        phase_retries[active_phase]=${setup_retry% }
    fi
    printf '\nSetup summary (%s)\n' "$profile"
    for phase in "${!phase_labels[@]}"; do
        printf '  %s: %s\n' "${phase_labels[phase]}" "${phase_states[phase]}"
        if [[ -n ${phase_retries[phase]:-} ]]; then
            printf '    Retry: %s\n' "${phase_retries[phase]}"
        fi
    done
}
trap 'print_summary "$?"' EXIT

announce_phase() {
    printf '\n==> %s\n' "${phase_labels[$1]}"
}

if [[ "$mode" == full ]]; then
    active_phase=$core_phase
    announce_phase "$core_phase"
    # Karabiner's background service can create its config directory during installation.
    /bin/bash -e "$repo_dir/scripts/link-config.sh" --karabiner-only "$profile"

    # Source the installer so later steps inherit the Homebrew PATH.
    source "$software_installer" "$profile"
    phase_states[core_phase]=complete
else
    for phase in "$core_phase" "$apps_phase" "$store_phase"; do
        phase_states[phase]='skipped (--config-only)'
    done
fi

active_phase=$config_phase
announce_phase "$config_phase"
/bin/bash -e "$repo_dir/scripts/link-config.sh" "$profile"
for script in "${setup_scripts[@]}"; do
    if [[ "$script" == configure-menubar-order ]]; then
        /bin/bash -e "$repo_dir/scripts/$script.sh" "$profile"
    else
        /bin/bash -e "$repo_dir/scripts/$script.sh"
    fi
done
phase_states[config_phase]=complete

active_phase=$gpg_phase
if [[ "$mode" == config-only ]] && { ! command -v gpgconf >/dev/null || ! type -P pinentry-mac >/dev/null; }; then
    phase_states[gpg_phase]='skipped (gpgconf or pinentry-mac not on PATH)'
else
    announce_phase "$gpg_phase"
    /bin/bash -e "$repo_dir/scripts/configure-gpg.sh" "${gpg_options[@]}"
    phase_states[gpg_phase]=complete
fi
active_phase=-1

apply_dock() {
    local status retry
    announce_phase "$dock_phase"
    if /bin/bash "$repo_dir/scripts/configure-dock.sh" "$profile"; then
        phase_states[dock_phase]=complete
        return 0
    else
        status=$?
        phase_states[dock_phase]="failed (exit $status)"
        printf -v retry '/bin/bash %q %s' "$repo_dir/scripts/configure-dock.sh" "$profile"
        phase_retries[dock_phase]=$retry
        return "$status"
    fi
}

if [[ "$mode" == config-only ]]; then
    apply_dock
    exit 0
fi

printf '\nCore setup complete.\n'
optional_status=0
set_bundle_retry() {
    local phase=$1 option=$2 retry
    printf -v retry '/bin/bash %q %s %s' "$software_installer" "$option" "$profile"
    phase_retries[phase]=$retry
}

install_optional_bundle() {
    local phase=$1 option=$2 status
    announce_phase "$phase"
    if /bin/bash "$software_installer" "$option" "$profile"; then
        phase_states[phase]=complete
    else
        status=$?
        phase_states[phase]="failed (exit $status)"
        set_bundle_retry "$phase" "$option"
        if (( phase == store_phase )); then
            printf 'Check App Store sign-in and the installer error above before retrying.\n' >&2
            optional_status=$status
        else
            printf '%s installation failed (exit %d). Continuing setup.\n' "${phase_labels[phase]}" "$status" >&2
            if (( optional_status == 0 )); then
                optional_status=$status
            fi
        fi
    fi
}
install_optional_bundle "$apps_phase" --optional

if [[ "$skip_app_store" == false ]]; then
    printf 'Open the Mac App Store and sign in with the Apple Account that owns the apps for this profile.\n' >&2
    while :; do
        printf 'Once signed in, type yes to continue or skip to install later: ' >&2
        if ! read -r answer; then
            printf '\nNo App Store sign-in confirmation received.\n' >&2
            skip_app_store=true
            break
        fi
        case "$answer" in
            [Yy]|[Yy][Ee][Ss]) break ;;
            [Ss][Kk][Ii][Pp]) skip_app_store=true; break ;;
            *) printf 'Enter yes or skip.\n' >&2 ;;
        esac
    done
fi

if [[ "$skip_app_store" == true ]]; then
    phase_states[store_phase]='skipped (sign in before retrying)'
    set_bundle_retry "$store_phase" --app-store
else
    install_optional_bundle "$store_phase" --app-store
fi
if apply_dock; then
    exit "$optional_status"
else
    dock_status=$?
    (( optional_status == 0 )) || exit "$optional_status"
    exit "$dock_status"
fi
