#!/usr/bin/env bash

#// set variables

scrDir="$(dirname "$(realpath "$0")")"
source "${scrDir}/globalcontrol.sh"
rofiConf="${confDir}/rofi/selector.rasi"
rofiStyleDir="${confDir}/rofi/styles"
rofiAssetDir="${confDir}/rofi/assets"

#// set rofi scaling

[[ "${rofiScale}" =~ ^[0-9]+$ ]] || rofiScale=10
r_scale="configuration {font: \"JetBrainsMono Nerd Font ${rofiScale}\";}"
elem_border=$(( border * 5 ))
icon_border=$(( elem_border - 5 ))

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

elm_width=$(( (20 + 12 + 16) * rofiScale ))
max_avail=$(( mon_x_res - (4 * rofiScale) ))
col_count=$(( max_avail / elm_width ))
[[ "${col_count}" -gt 5 ]] && col_count=5
[[ "${col_count}" -lt 1 ]] && col_count=1
r_override="window{width:100%;} listview{columns:${col_count};} element{orientation:vertical;border-radius:${elem_border}px;} element-icon{border-radius:${icon_border}px;size:20em;} element-text{enabled:false;}"

#// launch rofi menu

RofiSel=$(
    for f in "${rofiStyleDir}"/style_*.rasi; do
        [[ -e "$f" ]] || continue
        styleNum=$(basename "$f" .rasi)
        styleNum=${styleNum#style_}
        printf '%s\0icon\x1f%s\n' "$styleNum" "${rofiAssetDir}/style_${styleNum}.png"
    done | sort -n | rofi -dmenu -theme-str "${r_override}" -config "${rofiConf}" -select "${rofiStyle}"
)

#// apply rofi style

if [[ -n "${RofiSel}" ]]; then
    # Persist the choice directly in globalcontrol.sh (no separate config file).
    sed -i "s/^rofiStyle=.*/rofiStyle=\"${RofiSel}\"/" "${scrDir}/globalcontrol.sh"
    notify-send -e -a "Rofi Style" -r 91190 -t 2200 -h string:x-quickshell-skip-history:1 -i "${rofiAssetDir}/style_${RofiSel}.png" "Style ${RofiSel} applied"
fi
