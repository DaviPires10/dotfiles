#!/usr/bin/env bash

SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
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

printf "%%{F%s}%s%%{F-}\n" "$FG_COLOR" "$OUTPUT"
