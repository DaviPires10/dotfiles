#!/usr/bin/env bash

ICON_SHOWN=""
ICON_HIDDEN=""

prev=""
render() {
    local state out
    state=$(quickshell ipc call tray visible 2>/dev/null || true)
    if [[ "$state" == "true" ]]; then
        out="$ICON_SHOWN"
    else
        out="$ICON_HIDDEN"
    fi
    [[ "$out" == "$prev" ]] && return
    prev="$out"
    echo "$out"
}

render

while sleep 0.5; do
    render
done
