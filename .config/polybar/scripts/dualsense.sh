#!/usr/bin/env bash

info="$(dualsensectl battery 2>/dev/null)"
read -r percentage status <<< "$info"

[[ "$percentage" =~ ^[0-9]+$ ]] || { echo; exit 0; }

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
