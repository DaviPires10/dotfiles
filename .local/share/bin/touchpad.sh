#!/usr/bin/env bash
# Toggle the first touchpad device found via XInput.

line="$(xinput list --short | grep -i 'touchpad' | head -n1)"
id="$(grep -oE 'id=[0-9]+' <<<"${line}" | cut -d= -f2)"
if [[ -z "${id}" ]]; then
    echo "touchpad.sh: no touchpad device found" >&2
    exit 1
fi

enabled="$(xinput list-props "${id}" | awk -F: '/Device Enabled/ {gsub(/[[:space:]]/, "", $2); print $2; exit}')"

if [[ "${enabled}" == "1" ]]; then
    xinput disable "${id}" && notify-send -e -a "Touchpad" -u low -h string:x-quickshell-skip-history:1 "Touchpad disabled"
else
    xinput enable "${id}" && notify-send -e -a "Touchpad" -u low -h string:x-quickshell-skip-history:1 "Touchpad enabled"
fi
