#!/bin/bash

usage() {
    printf 'Usage: %s [--dry-run] SOURCE_EXT TARGET_EXT\n' "${0##*/}"
    printf 'Convert images in the current directory without overwriting existing files.\n'
    printf 'Extensions can be given with or without a leading dot.\n'
}

dry_run=false
case ${1-} in
    -h|--help) usage; exit 0 ;;
    --dry-run) dry_run=true; shift ;;
esac

if [[ $# -ne 2 ]]; then
    usage >&2
    exit 2
fi

src_ext=${1#.}
tgt_ext=${2#.}
if [[ ! "$src_ext" =~ ^[[:alnum:]]+$ || ! "$tgt_ext" =~ ^[[:alnum:]]+$ ]]; then
    printf 'Extensions must contain only letters and digits, with an optional leading dot.\n' >&2
    exit 2
fi

if ! "$dry_run" && ! command -v magick >/dev/null 2>&1; then
    printf 'ImageMagick is required: `magick` was not found on PATH.\n' >&2
    exit 1
fi

convert_image() (
    local input=$1 dest=$2 stage result named
    stage=$(mktemp -d ./.change-filetype.XXXXXXXX) || exit 1
    trap 'rm -rf -- "$stage"' EXIT

    # Stage a single output so failed conversions never leave a partial destination.
    result=$stage/.converted.$tgt_ext
    magick "$input" "$result" || exit 1
    shopt -s dotglob
    local outputs=("$stage"/*)
    if [[ ${#outputs[@]} -ne 1 || ! -f "$result" ]]; then
        printf 'Expected a single .%s output from %q.\n' "$tgt_ext" "$input" >&2
        exit 1
    fi

    named=$stage/${dest#./}
    mv -- "$result" "$named" || exit 1
    # Move into the current directory by basename; never replace an existing entry.
    mv -n -- "$named" . || exit 1
    [[ ! -e "$named" ]] || exit 2
)

shopt -s nullglob
matched=0
converted=0
skipped=0
failed=0

for file in ./*."$src_ext"; do
    [[ -f "$file" ]] || continue
    ((matched += 1))
    dest=${file%."$src_ext"}.$tgt_ext

    if [[ -e "$dest" || -L "$dest" ]]; then
        printf 'Skipping %q: destination %q already exists.\n' "$file" "$dest"
        ((skipped += 1))
    elif "$dry_run"; then
        printf 'Would convert %q -> %q\n' "$file" "$dest"
        ((converted += 1))
    else
        convert_image "$file" "$dest"
        case $? in
            0) printf 'Converted %q -> %q\n' "$file" "$dest"; ((converted += 1)) ;;
            2) printf 'Skipping %q: destination %q already exists.\n' "$file" "$dest"; ((skipped += 1)) ;;
            *) printf 'Failed to convert %q.\n' "$file" >&2; ((failed += 1)) ;;
        esac
    fi
done

if ((matched == 0)); then
    printf 'No .%s files found in the current directory.\n' "$src_ext"
elif "$dry_run"; then
    printf 'Dry run: %d would convert, %d skipped.\n' "$converted" "$skipped"
else
    printf '%d converted, %d skipped, %d failed.\n' "$converted" "$skipped" "$failed"
fi

exit "$((failed > 0))"
