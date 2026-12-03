#!/bin/bash
set -e

echo "Configuring GnuPG to use pinentry-mac..."

pinentry_prefix=$(brew --prefix pinentry-mac)
pinentry="$pinentry_prefix/bin/pinentry-mac"
if [[ ! -x "$pinentry" ]]; then
    echo "pinentry-mac not found at $pinentry. Install the Brewfile contents first." >&2
    exit 1
fi

gpg_home=$(gpgconf --list-dirs homedir)
config="$gpg_home/gpg-agent.conf"
if [[ -L "$config" || ( -e "$config" && ! -f "$config" ) ]]; then
    echo "Refusing to replace $config: it is not a regular file." >&2
    exit 1
fi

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
