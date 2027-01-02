#!/usr/bin/env bash

#// set variables

scrDir="$(dirname "$(realpath "$0")")"
source "${scrDir}/globalcontrol.sh"
rofiConf="${confDir}/rofi/selector.rasi"

#// set rofi scaling

[[ "${rofiScale}" =~ ^[0-9]+$ ]] || rofiScale=10
r_scale="configuration {font: \"JetBrainsMono Nerd Font ${rofiScale}\";}"
elem_border=$(( border * 5 ))

#// scale for monitor

mon_scale=100
if [[ -n "${WAYLAND_DISPLAY}" ]]; then
    read -r mon_x_res mon_scale < <(
        swaymsg -t get_outputs | jq -r '
            first(.[] | select(.focused == true)) // .[0]
            | "\(.rect.width) \(.scale * 100 | floor)"
        '
    )
else
    read -r mon_x_res output_name < <(
        i3-msg -t get_outputs | jq -r '
            first(.[] | select(.primary == true)) // .[0]
            | "\(.rect.width) \(.name)"
        '
    )

    if [[ -n "${output_name}" ]]; then
        scale=$(xrandr --verbose 2>/dev/null | awk -v out="$output_name" '
            $0 ~ out && /connected/ { found=1 }
            found && /Transform:/ {
                sub(/.*Transform:/, "")
                if ($0 ~ /[0-9]/) { print $1; exit }
                getline
                print $1
                exit
            }
        ')
        [[ -n "${scale}" ]] || scale=1.0
        mon_scale=$(awk -v s="${scale}" 'BEGIN {printf "%.0f", s * 100}')
    fi
fi

: "${mon_x_res:=1920}"

#// generate config

elm_width=$(( 50 * rofiScale ))
max_avail=$(( mon_x_res - (4 * rofiScale) ))
col_count=$(( max_avail / elm_width ))
[[ "${col_count}" -lt 1 ]] && col_count=1
r_override="window{width:100%;} listview{columns:${col_count};spacing:5em;} element{border-radius:${elem_border}px;orientation:vertical;} element-icon{size:28em;border-radius:0em;} element-text{padding:1em;}"

#// launch rofi menu

currentWall="$(basename "$(readlink "${cacheDir}/wall.set")")"
wallPathArray=("${wallAddCustomPath[@]}")
get_hashmap "${wallPathArray[@]}"
rofiSel=$(
    for i in "${!wallList[@]}"; do
        printf '%s\0icon\x1f%s\n' "$(basename "${wallList[i]}")" "${thmbDir}/${wallHash[i]}.sqre"
    done | rofi -dmenu -theme-str "${r_scale}" -theme-str "${r_override}" -config "${rofiConf}" -select "${currentWall}"
)

#// apply wallpaper

if [[ -n "${rofiSel}" ]]; then
    setWall=""
    for path in "${wallPathArray[@]}"; do
        [[ -n "${path}" ]] || continue
        setWall="$(find "${path}" -type f -name "${rofiSel}" -print -quit)"
        [[ -n "${setWall}" ]] && break
    done
    if [[ -n "${setWall}" ]]; then
        "${scrDir}/wallpaper.sh" -s "${setWall}"
        notify-send -e -a "Wallpaper" -h string:x-quickshell-skip-history:1 -i "${thmbDir}/$(set_hash "${setWall}").sqre" "Wallpaper changed" "${rofiSel}"
    fi
fi
