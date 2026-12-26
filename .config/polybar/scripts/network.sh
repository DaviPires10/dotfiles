#!/usr/bin/env bash

SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
INI_FILE="$SCRIPT_DIR/../colors.ini"

BG_COLOR=$(grep -E "^foreground" "$INI_FILE" | awk -F'=' '{gsub(/ /,"",$2); print $2}')
FG_COLOR=$(
  h=${BG_COLOR#"#"};
  printf "#%02X%02X%02X" \
  $((255-0x${h:0:2})) \
  $((255-0x${h:2:2})) \
  $((255-0x${h:4:2}))
)

WIFI_ICON_0="󰤯 "
WIFI_ICON_1="󰤟 "
WIFI_ICON_2="󰤢 "
WIFI_ICON_3="󰤥 "
WIFI_ICON_4="󰤨 "
ICON_DISCONNECTED="󰌙 "
ICON_ETHERNET="󰌘 "

OUTPUT=""

# ---- Get default route interface ----
default_if=""

while read -r iface destination _; do
    if [[ "$destination" == "00000000" ]]; then
        default_if="$iface"
        break
    fi
done < /proc/net/route

# No default route
if [[ -z "$default_if" ]]; then
    OUTPUT="$ICON_DISCONNECTED"

# ---- Ethernet ----
elif [[ -f "/sys/class/net/$default_if/type" ]] && \
     [[ "$(cat /sys/class/net/$default_if/type)" == "1" ]] && \
     [[ ! -d "/sys/class/net/$default_if/wireless" ]]; then
    OUTPUT="$ICON_ETHERNET"

# ---- Wireless ----
elif [[ -d "/sys/class/net/$default_if/wireless" ]]; then

    # Extract quality for the specific interface
    quality=$(awk -v iface="$default_if" '
        $1 ~ iface":" {
            gsub(":", "", $3)
            print int($3)
        }
    ' /proc/net/wireless)

    if [[ -n "$quality" ]]; then
        # quality is usually out of 70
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

# ---- Final Polybar formatted output ----
printf "%%{F%s}%s%%{F-}\n" "$FG_COLOR" "$OUTPUT"
