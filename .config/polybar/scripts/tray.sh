#!/usr/bin/env bash

CLASS="stalonetray"
ICON_SHOWN=""
ICON_HIDDEN=""

prev=""
render() {
    local out
    if i3-msg -t get_tree | jq -e --arg CLASS "$CLASS" '
        recurse(.nodes[]?, .floating_nodes[]?)
        | select(.type == "workspace" and .name != "__i3_scratch")
        | recurse(.nodes[]?, .floating_nodes[]?)
        | select(.window_properties?.class == $CLASS)
    ' > /dev/null; then
        out="$ICON_SHOWN"
    else
        out="$ICON_HIDDEN"
    fi
    [[ "$out" == "$prev" ]] && return
    prev="$out"
    echo "$out"
}

render

while IFS= read -r _; do
    render
done < <(i3-msg -t subscribe '[ "window" ]')
