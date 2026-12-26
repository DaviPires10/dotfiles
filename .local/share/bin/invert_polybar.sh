#!/usr/bin/env bash

# Set variables
scrDir=$(dirname "$(realpath "$0")")
source "$scrDir/globalcontrol.sh"

file="${confDir}/polybar/colors.ini"
[[ -f "$file" ]] || { echo "Error: $file not found" >&2; exit 1; }
tmp=$(mktemp) || exit 1
trap 'rm -f "$tmp"' EXIT

invert_rgb() {
    local rgb=$1
    printf '%02X%02X%02X' \
        $((255 - 0x${rgb:0:2})) \
        $((255 - 0x${rgb:2:2})) \
        $((255 - 0x${rgb:4:2}))
}

while IFS= read -r line; do
    if [[ $line =~ ^([[:space:]]*[^=]+=[[:space:]]*#)([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})([[:space:]]*)$ ]]; then
        prefix=${BASH_REMATCH[1]}
        hex=${BASH_REMATCH[2]}
        suffix=${BASH_REMATCH[3]}

        if (( ${#hex} == 8 )); then
            alpha=${hex:0:2}
            rgb=${hex:2:6}
        else
            alpha=
            rgb=$hex
        fi

        printf '%s%s%s%s\n' \
            "$prefix" \
            "$alpha" \
            "$(invert_rgb "$rgb")" \
            "$suffix"
    else
        printf '%s\n' "$line"
    fi
done < "$file" > "$tmp"

# Write back in place so permissions and ownership are preserved.
cat "$tmp" > "$file"
polybar-msg cmd restart
