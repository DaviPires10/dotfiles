#!/usr/bin/env bash
# Toggle the first touchpad device found via XInput.

name="$(xinput list --name-only | awk 'tolower($0) ~ /touchpad/ {print; exit}')"
if [[ -z "${name}" ]]; then
    echo "touchpad.sh: no touchpad device found" >&2
    exit 1
fi

id="$(xinput list --id-only "${name}")"
enabled="$(xinput list-props "${id}" | awk -F: '/Device Enabled/ {gsub(/[[:space:]]/, "", $2); print $2; exit}')"

if [[ "${enabled}" == "1" ]]; then
    xinput disable "${id}" && notify-send -u low "Touchpad disabled"
else
    xinput enable "${id}" && notify-send -u low "Touchpad enabled"
fi
