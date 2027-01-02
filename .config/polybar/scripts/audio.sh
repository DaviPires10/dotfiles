#!/usr/bin/env bash

json=0
for arg in "$@"; do
    case "$arg" in
        --json) json=1 ;;
        *)
            printf 'usage: %s [--json]\n' "$0" >&2
            exit 2
            ;;
    esac
done

ICON_HEADPHONES=""
ICON_BLUETOOTH="󰂰"
ICON_HDMI=""
ICON_MUTED="󰸈"
ICON_MUTED_HEADPHONES="󰟎"

render() {
    local sink port volume=0 mute="" icon pct text is_headphones=0 output_type=speaker
    local sinks line mute_val="" vol_line="" in_target=0

    sink=$(pactl get-default-sink 2>/dev/null)
    if [[ -z "$sink" ]]; then
        if (( json )); then
            printf '{"output":"none","muted":true,"volume":0}\n'
        else
            echo
        fi
        return
    fi

    if [[ "$sink" == *bluez* ]]; then
        output_type="bluetooth"
    fi

    sinks=$(pactl list sinks 2>/dev/null)
    while IFS= read -r line; do
        case "$line" in
            "Sink #"*) in_target=0 ;;
            $'\tName: '*)
                if [[ "${line#*Name: }" == "$sink" ]]; then
                    in_target=1
                else
                    in_target=0
                fi ;;
        esac
        (( in_target )) || continue
        case "$line" in
            *$'\tMute: '*) mute_val="${line##*Mute: }" ;;
            *$'\tVolume: '*) vol_line="$line" ;;
            *$'\tActive Port: '*) port="${line#*Active Port: }" ;;
        esac
    done <<< "$sinks"

    [[ "$vol_line" =~ ([0-9]+)% ]] && volume=${BASH_REMATCH[1]}
    mute="$mute_val"

    if [[ "$output_type" == "bluetooth" ]]; then
        icon="$ICON_BLUETOOTH"
    else
        case "$port" in
            *hdmi*)                icon="$ICON_HDMI"; output_type="hdmi" ;;
            *headphone*|*headset*) icon="$ICON_HEADPHONES"; is_headphones=1; output_type="headphones" ;;
            *)                     icon=""; output_type="speaker" ;;
        esac
    fi

    if (( json )); then
        local muted=false
        [[ "$mute" == "yes" ]] && muted=true
        printf '{"output":"%s","muted":%s,"volume":%d}\n' "$output_type" "$muted" "$volume"
        return
    fi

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
