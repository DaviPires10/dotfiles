#!/usr/bin/env bash

# Single tree query returns both floating and sticky state.
read -r win_float win_sticky < <(
    i3-msg -t get_tree | jq -r '
        recurse(.nodes[], .floating_nodes[])
        | select(.focused == true)
        | "\(.floating != "off") \(.sticky)"
    '
)

# Pin/unpin:
#  - tiled + unlocked -> make floating and sticky
#  - floating + locked -> unpin and return to tiling
#  - mixed states -> flip sticky only
if [[ "$win_float" == "$win_sticky" ]]; then
    i3-msg "sticky toggle, floating toggle"
else
    i3-msg "sticky toggle"
fi
