#!/usr/bin/env bash
# Dropdown terminal usage: dropterm.sh [alacritty|kitty]

TERMINAL="${1:-}"

case "$TERMINAL" in
    kitty)
        CLASS="kitty-dropterm"
        TERMINAL_CMD=(kitty --class "$CLASS")
        ;;
    alacritty)
        CLASS="alacritty-dropterm"
        TERMINAL_CMD=(alacritty --class "$CLASS")
        ;;
    *)
        echo "Invalid or missing terminal argument. Usage: $0 [kitty|alacritty]" >&2
        exit 1
        ;;
esac

tree=$(i3-msg -t get_tree)

has_window() {
    jq -e --arg CLASS "$CLASS" "$1" <<< "$tree" >/dev/null
}

if has_window '
    recurse(.nodes[]?, .floating_nodes[]?)
    | select(.window_properties.class == $CLASS)
'; then
    if has_window '
        recurse(.nodes[]?)
        | select(.type == "workspace" and .name == "__i3_scratch")
        | recurse(.nodes[]?, .floating_nodes[]?)
        | select(.window_properties.class == $CLASS)
    '; then
        i3-msg "[class=\"$CLASS\"] scratchpad show, focus"
    else
        i3-msg "[class=\"$CLASS\"] move scratchpad"
    fi
else
    echo "Creating new i3 scratchpad terminal"
    "${TERMINAL_CMD[@]}" &

    # Wait for the window to map instead of a fixed 0.1s race.
    for _ in {1..50}; do
        sleep 0.1
        if jq -e --arg CLASS "$CLASS" '
            recurse(.nodes[]?, .floating_nodes[]?)
            | select(.window_properties.class == $CLASS)
        ' <<< "$(i3-msg -t get_tree)" >/dev/null; then
            break
        fi
    done

    i3-msg "[class=\"$CLASS\"] scratchpad show, focus"
fi
