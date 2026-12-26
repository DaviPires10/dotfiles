#!/usr/bin/env bash

FILE="${XDG_CONFIG_HOME:-$HOME/.config}/polybar/glyphs.ini"

change_style() {
    sed -i -e "s/^gleft = .*/gleft = $1/" -e "s/^gright = .*/gright = $2/" "$FILE"
    polybar-msg cmd restart >/dev/null 2>&1
}

MENU="$(rofi -i -dmenu -config "${XDG_CONFIG_HOME:-$HOME/.config}/rofi/clipboard.rasi" \
    -sep "|" -theme-str "entry { placeholder: \"Polybar Style...\";}" \
    -theme-str "configuration {font: \"JetBrainsMono Nerd Font 11\";}" \
    <<< "  Style 1|  Style 2|  Style 3|  Style 4|  Style 5|  Style 6|  Style 7|  Style 8")"

[[ -n "$MENU" ]] || exit 0

case "$MENU" in
    *"Style 1") change_style   ;;
    *"Style 2") change_style   ;;
    *"Style 3") change_style   ;;
    *"Style 4") change_style   ;;
    *"Style 5") change_style   ;;
    *"Style 6") change_style   ;;
    *"Style 7") change_style   ;;
    *"Style 8") change_style   ;;
esac
