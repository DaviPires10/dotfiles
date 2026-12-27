#!/usr/bin/env bash
# Pin/unpin the focused window.
#   tiled   + unlocked -> floating + sticky
#   floating + locked  -> tiled (unpinned)
#   mixed              -> flip sticky only

read -r floating sticky < <(
    i3-msg -t get_tree | jq -r '
        first(
            recurse(.nodes[]?, .floating_nodes[]?)
            | select(.focused == true and .window != null)
        )
        | "\(.floating == "auto_on" or .floating == "user_on") \(.sticky)"
    '
)

if [[ -z "${floating}" ]]; then
    exit 0
fi

if [[ "${floating}" == "${sticky}" ]]; then
    i3-msg 'sticky toggle, floating toggle' >/dev/null
else
    i3-msg 'sticky toggle' >/dev/null
fi
