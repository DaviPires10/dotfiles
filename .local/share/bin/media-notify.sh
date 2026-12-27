#!/usr/bin/env bash
set -euo pipefail

title="${1:-}"
artist="${2:-}"
player="${3:-}"
position="${4:-}"
art_url="${5:-}"

escape_markup() {
    local value="$1"
    value="${value//&/&amp;}"
    value="${value//</&lt;}"
    value="${value//>/&gt;}"
    printf '%s' "$value"
}

body="<b>$(escape_markup "$title")</b>"
if [ -n "$artist" ]; then
    body+="<br>$(escape_markup "$artist")"
fi
detail="$(escape_markup "$player")"
if [ -n "$position" ]; then
    detail+="${detail:+ · }$position"
fi
if [ -n "$detail" ]; then
    body+="<br>$detail"
fi

art=""
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/media-art"

if [ -n "$art_url" ]; then
    case "$art_url" in
        http://*|https://*)
            mkdir -p "$cache_dir"
            hash="$(printf '%s' "$art_url" | md5sum | awk '{print $1}')"
            dest="$cache_dir/$hash"
            if [ ! -s "$dest" ]; then
                tmp="$cache_dir/.download.$$"
                if curl -LfsS --max-time 4 -o "$tmp" "$art_url" 2>/dev/null && [ -s "$tmp" ]; then
                    mv -f "$tmp" "$dest"
                fi
                rm -f "$tmp"
            fi
            if [ -s "$dest" ]; then
                art="$dest"
            fi
            ;;
        file://*)
            art="${art_url#file://}"
            ;;
        *)
            art="$art_url"
            ;;
    esac
    if [ -n "$art" ] && [ ! -s "$art" ]; then
        art=""
    fi
fi

args=(notify-send -a "Now Playing" -u low -t 3000
    -h "string:x-quickshell-media-player:1")
if [ -n "$art" ]; then
    args+=(-h "string:image-path:$art")
fi
args+=("Now Playing" "$body")

status=0
"${args[@]}" || status=$?
exit "$status"
