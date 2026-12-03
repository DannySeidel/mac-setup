#!/bin/bash
set -e

check_config() {
    local gpg_home=$1 config="$1/gpg-agent.conf"
    if [[ ( -e "$gpg_home" || -L "$gpg_home" ) && ! -d "$gpg_home" ]]; then
        echo "Cannot configure GnuPG: its home is not a directory: $gpg_home" >&2
        return 1
    fi
    if [[ -L "$config" || ( -e "$config" && ! -f "$config" ) ]]; then
        echo "Refusing to replace $config: it is not a regular file." >&2
        return 1
    fi
    if [[ -e "$config" && ! -r "$config" ]]; then
        echo "Cannot read GnuPG configuration: $config" >&2
        return 1
    fi
}

check_only=false
if [[ ${1:-} == --check ]]; then
    check_only=true
    shift
fi

pinentry=
case "$#:${1:-}" in
    0:) ;;
    1:--if-installed)
        if ! command -v gpgconf >/dev/null || ! pinentry=$(type -P pinentry-mac); then
            if [[ "$check_only" == false ]]; then
                echo "Skipping GnuPG setup: gpgconf and pinentry-mac must already be on PATH." >&2
            fi
            exit 0
        fi
        ;;
    *) echo "Usage: configure-gpg.sh [--check] [--if-installed]" >&2; exit 1 ;;
esac

if [[ "$check_only" == true ]]; then
    if command -v gpgconf >/dev/null; then
        gpg_home=$(gpgconf --list-dirs homedir)
    else
        gpg_home=${GNUPGHOME:-"$HOME/.gnupg"}
    fi
    check_config "$gpg_home"
    exit 0
fi

echo "Configuring GnuPG to use pinentry-mac..."

if [[ -z "$pinentry" ]]; then
    pinentry_prefix=$(brew --prefix pinentry-mac)
    pinentry="$pinentry_prefix/bin/pinentry-mac"
fi
if [[ ! -x "$pinentry" ]]; then
    echo "pinentry-mac not found at $pinentry. Install the Brewfile contents first." >&2
    exit 1
fi

gpg_home=$(gpgconf --list-dirs homedir)
check_config "$gpg_home"
config="$gpg_home/gpg-agent.conf"

umask 077
mkdir -p "$gpg_home"

existing=/dev/null
if [[ -f "$config" ]]; then
    existing="$config"
fi

tmp=$(mktemp "$gpg_home/.gpg-agent.conf.XXXXXX")
trap 'rm -f "$tmp"' EXIT

{
    awk '!/^[[:space:]]*pinentry-program([[:space:]]|$)/' "$existing"
    printf 'pinentry-program %s\n' "$pinentry"
} > "$tmp"

if ! cmp -s "$tmp" "$existing"; then
    mv -f "$tmp" "$config"
fi

gpgconf --reload gpg-agent
