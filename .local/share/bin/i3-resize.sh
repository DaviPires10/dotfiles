#!/usr/bin/env bash
# Directional resize for the focused i3 window.
# Tiled windows move the edge closest to the pressed direction; floating windows
# scale around their center.

direction="${1:-}"
step=30
min_width=80
min_height=60

case "${direction}" in
left | right | up | down) ;;
*)
    echo "usage: i3-resize.sh <left|right|up|down>" >&2
    exit 2
    ;;
esac

info="$(i3-msg -t get_tree | jq -c '
    first(
        .. | objects | select(.type == "workspace") |
        . as $ws |
        ($ws | .. | objects | select(.type == "con" and .focused == true and .window != null)) as $focused |
        {
            window: $focused.window,
            rect: $focused.rect,
            floating: ($focused.floating // "user_off"),
            ws: $ws.rect
        }
    )
')"

if [[ -z "${info}" || "${info}" == "null" ]]; then
    exit 0
fi

read -r win x y width height floating wsx wsy wsw wsh \
    < <(jq -r '[.window, .rect.x, .rect.y, .rect.width, .rect.height, .floating, .ws.x, .ws.y, .ws.width, .ws.height] | @tsv' <<<"${info}")

if [[ "${floating}" == *_on ]]; then
    new_width="${width}"
    new_height="${height}"
    new_x="${x}"
    new_y="${y}"

    case "${direction}" in
    left | right)
        if [[ "${direction}" == "right" ]]; then
            new_width=$((width + step))
        else
            new_width=$((width - step))
        fi
        ((new_width < min_width)) && new_width="${min_width}"
        new_x=$((x + (width - new_width) / 2))
        ;;
    up | down)
        if [[ "${direction}" == "down" ]]; then
            new_height=$((height + step))
        else
            new_height=$((height - step))
        fi
        ((new_height < min_height)) && new_height="${min_height}"
        new_y=$((y + (height - new_height) / 2))
        ;;
    esac

    i3-msg "[id=${win}] resize set ${new_width} px ${new_height} px; [id=${win}] move absolute position ${new_x} ${new_y}" >/dev/null
    exit 0
fi

center_x=$((x + width / 2))
center_y=$((y + height / 2))
ws_center_x=$((wsx + wsw / 2))
ws_center_y=$((wsy + wsh / 2))

action=""
axis=""

case "${direction}" in
left | right)
    axis="width"
    if ((center_x <= ws_center_x)); then
        # Left tile: left moves its right edge inward, right moves it outward.
        if [[ "${direction}" == "left" ]]; then
            action="shrink"
        else
            action="grow"
        fi
    else
        # Right tile: left moves its left edge outward, right moves it inward.
        if [[ "${direction}" == "left" ]]; then
            action="grow"
        else
            action="shrink"
        fi
    fi
    ;;
up | down)
    axis="height"
    if ((center_y <= ws_center_y)); then
        # Top tile: up moves its bottom edge inward, down moves it outward.
        if [[ "${direction}" == "up" ]]; then
            action="shrink"
        else
            action="grow"
        fi
    else
        # Bottom tile: up moves its top edge outward, down moves it inward.
        if [[ "${direction}" == "up" ]]; then
            action="grow"
        else
            action="shrink"
        fi
    fi
    ;;
esac

i3-msg "resize ${action} ${axis} ${step} px" >/dev/null
