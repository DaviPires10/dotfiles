#!/usr/bin/env bash

ICON_HEADPHONES=""
ICON_BLUETOOTH="󰂰"
ICON_HDMI=""
ICON_MUTED="󰸈"
ICON_MUTED_HEADPHONES="󰟎"

render() {
    local sink port volume mute icon pct text is_headphones=0 vol_line mute_line

    sink=$(pactl get-default-sink 2>/dev/null)
    [[ -n "$sink" ]] || { echo; return; }

    if [[ "$sink" == *bluez* ]]; then
        icon="$ICON_BLUETOOTH"
    else
        port=$(pactl list sinks 2>/dev/null | awk -v s="$sink" '
            $1 == "Name:" && $2 == s { f=1 }
            f && $1 == "Active" && $2 == "Port:" { print $3; exit }
        ')
        case "$port" in
            *hdmi*)                icon="$ICON_HDMI" ;;
            *headphone*|*headset*) icon="$ICON_HEADPHONES"; is_headphones=1 ;;
            *)                     icon="" ;;
        esac
    fi

    vol_line=$(pactl get-sink-volume "$sink" 2>/dev/null)
    [[ "$vol_line" =~ ([0-9]+)% ]] && volume=${BASH_REMATCH[1]} || volume=0
    mute_line=$(pactl get-sink-mute "$sink" 2>/dev/null)
    mute=${mute_line##* }

    if [[ "$mute" == "yes" ]]; then
        if (( is_headphones )); then
            text="${ICON_MUTED_HEADPHONES}Muted"
        else
            text="${ICON_MUTED}Muted"
        fi
    else
        if [[ -z "$icon" ]]; then
            if   (( volume == 0 )); then icon=""
            elif (( volume < 34 )); then icon=""
            elif (( volume < 67 )); then icon=""
            else                        icon=""
            fi
        fi
        printf -v pct "%3d" "$volume"
        text="${icon} ${pct}%"
    fi

    printf "%s\n" "$text"
}

prev=""
update() {
    local out
    out=$(render)
    [[ "$out" == "$prev" ]] && return
    prev="$out"
    echo "$out"
}

update

# Event-driven: reacts instantly to volume, mute, default-sink, port, BT events.
# Process substitution keeps `prev` in this shell so duplicate events stay silent.
while true; do
    while IFS= read -r event; do
        case "$event" in
            *"on sink"*|*"on server"*|*"on card"*) update ;;
        esac
    done < <(stdbuf -oL pactl subscribe 2>/dev/null)
    sleep 1
done
