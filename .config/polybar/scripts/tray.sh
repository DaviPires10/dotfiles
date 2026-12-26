#!/bin/bash

# Configuration
CLASS="stalonetray"
ICON_SHOWN=""
ICON_HIDDEN=""

check_stalonetray() {
    # We look for the window class, but filter OUT anything 
    # that is currently a child of the "__i3_scratch" workspace.
    if i3-msg -t get_tree | jq -e --arg CLASS "$CLASS" '
        recurse(.nodes[]?, .floating_nodes[]?)
        | select(.type == "workspace" and .name != "__i3_scratch")
        | recurse(.nodes[]?, .floating_nodes[]?)
        | select(.window_properties.class == $CLASS)
    ' > /dev/null; then
        echo "$ICON_SHOWN"
    else
        echo "$ICON_HIDDEN"
    fi
}

# Initial state
check_stalonetray

# Listen for window events (moving to/from scratchpad triggers a window event)
i3-msg -t subscribe '[ "window" ]' | while read -r _; do
    check_stalonetray
done
