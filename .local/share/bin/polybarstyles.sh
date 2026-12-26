#!/usr/bin/env bash

# Set variables
scrDir=$(dirname "$(realpath "$0")")
source "$scrDir/globalcontrol.sh"
roconf="${confDir}/rofi/clipboard.rasi"
stylesFile="${confDir}/polybar/glyphs.ini"

# Set rofi scaling
[[ "${rofiScale}" =~ ^[0-9]+$ ]] || rofiScale=11
r_scale="configuration {font: \"JetBrainsMono Nerd Font ${rofiScale}\";}"

options=(
    "  Style 1"
    "  Style 2"
    "  Style 3"
    "  Style 4"
    "  Style 5"
    "  Style 6"
    "  Style 7"
    "  Style 8"
)

selected_item=$(printf '%s\n' "${options[@]}" | rofi -i -dmenu -theme-str "entry { placeholder: \"Polybar Style...\";}" -theme-str "${r_scale}" -config "${roconf}")
if [[ -n "$selected_item" ]]; then
    read -r gleft gright _ <<< "$selected_item"
    sed -i -e "s/gleft  = .*/gleft  = ${gleft}/g" -e "s/gright = .*/gright = ${gright}/g" "$stylesFile"
    "${scrDir}/refresh.sh" &>/dev/null
fi
