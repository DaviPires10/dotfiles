#!/usr/bin/env bash

#// lock instance
lockFile="${XDG_RUNTIME_DIR:-/tmp}/wallpaper-$(id -u)-$(basename "$0").lock"
if [[ -e "${lockFile}" ]]; then
    echo "An instance of the script is already running..." >&2
    exit 1
fi
touch "${lockFile}"
trap 'rm -f "${lockFile}"' EXIT

#// define functions

Wall_Cache()
{
    ln -fs "${wallList[setIndex]}" "${wallSet}"
    ln -fs "${wallList[setIndex]}" "${wallCur}"
    "${scrDir}/wallcache.sh" -w "${wallList[setIndex]}" &>/dev/null
    "${scrDir}/dcoldeploy.sh" "${wallList[setIndex]}" &
    ln -fs "${thmbDir}/${wallHash[setIndex]}.sqre" "${wallSqr}"
    ln -fs "${thmbDir}/${wallHash[setIndex]}.thmb" "${wallTmb}"
    ln -fs "${thmbDir}/${wallHash[setIndex]}.blur" "${wallBlr}"
    ln -fs "${thmbDir}/${wallHash[setIndex]}.quad" "${wallQad}"
    ln -fs "${dcolDir}/${wallHash[setIndex]}.dcol" "${wallDcl}"
}

Wall_Change()
{
    local curWall i n=${#wallList[@]}
    curWall="$(set_hash "${wallSet}")"
    for i in "${!wallHash[@]}"; do
        if [[ "${curWall}" == "${wallHash[i]}" ]]; then
            if [[ "${1}" == "n" ]]; then
                setIndex=$(( (i + 1) % n ))
            elif [[ "${1}" == "p" ]]; then
                setIndex=$(( (i - 1 + n) % n ))
            fi
            break
        fi
    done
    Wall_Cache
}

#// set variables

scrDir="$(dirname "$(realpath "$0")")"
source "${scrDir}/globalcontrol.sh"
wallSet="${cacheDir}/wall.set"
wallCur="${cacheDir}/wall.cur"
wallSqr="${cacheDir}/wall.sqre"
wallTmb="${cacheDir}/wall.thmb"
wallBlr="${cacheDir}/wall.blur"
wallQad="${cacheDir}/wall.quad"
wallDcl="${cacheDir}/wall.dcol"

#// check wall

setIndex=0
wallPathArray=("${wallAddCustomPath[@]}")
get_hashmap "${wallPathArray[@]}"
if [[ ! -e "$(readlink -f "${wallSet}")" ]]; then
    echo "fixing link :: ${wallSet}"
    ln -fs "${wallList[setIndex]}" "${wallSet}"
fi

#// evaluate options

xtrans=""
while getopts "nps:" option; do
    case $option in
    n ) # set next wallpaper
        xtrans="grow"
        Wall_Change n
        ;;
    p ) # set previous wallpaper
        xtrans="outer"
        Wall_Change p
        ;;
    s ) # set input wallpaper
        if [[ -n "${OPTARG}" && -f "${OPTARG}" ]]; then
            get_hashmap "${OPTARG}"
        fi
        Wall_Cache
        ;;
    * ) # invalid option
        echo "... invalid option ..."
        echo "$(basename "${0}") -[option]"
        echo "-n : set next wall"
        echo "-p : set previous wall"
        echo "-s : set input wallpaper"
        exit 1 ;;
    esac
done

#// apply wallpaper

echo ":: applying wall :: \"$(readlink -f "${wallSet}")\""
if [[ -n "${WAYLAND_DISPLAY}" ]]; then
    #// check swww daemon
    if ! swww query &>/dev/null; then
        swww-daemon --format xrgb &
        swww query && swww restore
    fi

    [[ -n "${xtrans}" ]] || xtrans="grow"
    [[ -n "${wallFramerate}" ]] || wallFramerate=60
    [[ -n "${wallTransDuration}" ]] || wallTransDuration=0.4

    swww img "$(readlink "${wallSet}")" \
        --transition-bezier .43,1.19,1,.4 \
        --transition-type "${xtrans}" \
        --transition-duration "${wallTransDuration}" \
        --transition-fps "${wallFramerate}" \
        --invert-y &
else
    xwallpaper --zoom "${wallSet}"
fi

"${scrDir}/refresh.sh" &>/dev/null
