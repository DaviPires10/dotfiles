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

info="$(dualsensectl battery 2>/dev/null)"
read -r percentage status <<< "$info"

[[ "$percentage" =~ ^[0-9]+$ ]] || { (( json )) && printf '{"connected":false}\n'; exit 0; }

if (( json )); then
    charging=false
    [[ "$status" == "charging" ]] && charging=true
    printf '{"connected":true,"percentage":%d,"charging":%s}\n' "$percentage" "$charging"
    exit 0
fi

if [[ "$status" == "charging" ]]; then
    icon="󰨢"
elif (( percentage <= 25 )); then
    icon="󰝌"
elif (( percentage <= 50 )); then
    icon="󰝎"
elif (( percentage <= 75 )); then
    icon="󰝏"
else
    icon="󰝍"
fi
printf "%s %3s%% \n" "$icon" "$percentage"
