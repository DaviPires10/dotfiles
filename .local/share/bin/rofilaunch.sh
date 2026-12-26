#!/usr/bin/env bash

#// set variables

scrDir="$(dirname "$(realpath "$0")")"
source "${scrDir}/globalcontrol.sh"
roconf="${confDir}/rofi/styles/style_${rofiStyle}.rasi"

[[ "${rofiScale}" =~ ^[0-9]+$ ]] || rofiScale=10

if [[ ! -f "${roconf}" ]]; then
    roconf="$(find "${confDir}/rofi/styles" -type f -name "style_*.rasi" | sort -t '_' -k 2 -n | head -n1)"
fi

#// rofi action

case "${1:-}" in
    d|--drun) r_mode="drun" ;;
    w|--window) r_mode="window" ;;
    f|--filebrowser) r_mode="filebrowser" ;;
    h|--help)
        printf '%s [action]\n' "$(basename "$0")"
        printf 'd :  drun mode\n'
        printf 'w :  window mode\n'
        printf 'f :  filebrowser mode,\n'
        exit 0
        ;;
    *) r_mode="drun" ;;
esac

#// set overrides

wind_border=$(( border * 3 ))
if [[ "${border}" -eq 0 ]]; then
    elem_border="10"
else
    elem_border=$(( border * 2 ))
fi
r_override="window {border: ${width}px; border-radius: ${wind_border}px;} element {border-radius: ${elem_border}px;}"
r_scale="configuration {font: \"JetBrainsMono Nerd Font ${rofiScale}\";}"
i_override="$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'")"
i_override="configuration {icon-theme: \"${i_override}\";}"

#// launch rofi

rofi -show "${r_mode}" -theme-str "${r_scale}" -theme-str "${r_override}" -theme-str "${i_override}" -config "${roconf}"
