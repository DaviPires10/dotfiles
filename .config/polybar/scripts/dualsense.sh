#!/bin/bash

info="$(dualsensectl battery 2>/dev/null)"

[[ -z "$info" ]] && echo && exit 0

status="$(awk '{print $2}' <<< "$info")"
percentage="$(grep -oE '[0-9]+' <<< "$info")"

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
