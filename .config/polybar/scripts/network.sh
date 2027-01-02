#!/usr/bin/env bash

plain=0
json=0
for arg in "$@"; do
    case "$arg" in
        --plain) plain=1 ;;
        --json) json=1 ;;
        *)
            printf 'usage: %s [--plain|--json]\n' "$0" >&2
            exit 2
            ;;
    esac
done

SOURCE="${BASH_SOURCE[0]}"
if [[ "$SOURCE" == */* ]]; then
    SCRIPT_DIR="${SOURCE%/*}"
else
    SCRIPT_DIR="."
fi
INI_FILE="$SCRIPT_DIR/../colors.ini"

foreground=""
while IFS='=' read -r key value; do
    [[ "${key//[[:space:]]/}" == "foreground" ]] || continue
    foreground="${value//[[:space:]]/}"
    break
done < "$INI_FILE"

hex="${foreground#\#}"
printf -v FG_COLOR "#%02X%02X%02X" \
    $((255 - 16#${hex:0:2})) \
    $((255 - 16#${hex:2:2})) \
    $((255 - 16#${hex:4:2}))

WIFI_ICON_0="󰤯 "
WIFI_ICON_1="󰤟 "
WIFI_ICON_2="󰤢 "
WIFI_ICON_3="󰤥 "
WIFI_ICON_4="󰤨 "
ICON_DISCONNECTED="󰌙 "
ICON_ETHERNET="󰌘 "

OUTPUT=""
default_if=""
network_type="disconnected"
signal_percent=0

while read -r iface destination _; do
    if [[ "$destination" == "00000000" ]]; then
        default_if="$iface"
        break
    fi
done < /proc/net/route

if [[ -z "$default_if" ]]; then
    OUTPUT="$ICON_DISCONNECTED"

else
    iftype=""
    [[ -r "/sys/class/net/$default_if/type" ]] &&
        read -r iftype < "/sys/class/net/$default_if/type"

    if [[ "$iftype" == "1" && ! -d "/sys/class/net/$default_if/wireless" ]]; then
        OUTPUT="$ICON_ETHERNET"
        network_type="ethernet"

    elif [[ -d "/sys/class/net/$default_if/wireless" ]]; then
        quality=""
        while read -r ifname _ qraw _; do
            if [[ "$ifname" == "${default_if}:" ]]; then
                quality="${qraw//[^0-9]/}"
                break
            fi
        done < /proc/net/wireless

        if [[ -n "$quality" ]]; then
            percent=$(( quality * 100 / 70 ))
            (( percent > 100 )) && percent=100
            signal_percent=$percent
            network_type="wifi"
            if   (( percent < 20 )); then OUTPUT="$WIFI_ICON_0"
            elif (( percent < 40 )); then OUTPUT="$WIFI_ICON_1"
            elif (( percent < 60 )); then OUTPUT="$WIFI_ICON_2"
            elif (( percent < 80 )); then OUTPUT="$WIFI_ICON_3"
            else                          OUTPUT="$WIFI_ICON_4"
            fi
        else
            OUTPUT="$ICON_DISCONNECTED"
        fi
    else
        OUTPUT="$ICON_DISCONNECTED"
    fi
fi

if (( json )); then
    if [[ "$network_type" == "wifi" ]]; then
        printf '{"type":"wifi","signal":%d}\n' "$signal_percent"
    else
        printf '{"type":"%s"}\n' "$network_type"
    fi
elif (( plain )); then
    printf "%s\n" "$OUTPUT"
else
    printf "%%{F%s}%s%%{F-}\n" "$FG_COLOR" "$OUTPUT"
fi
