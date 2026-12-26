#!/usr/bin/env bash

#// set variables

scrDir="$(dirname "$(realpath "$0")")"
source "${scrDir}/globalcontrol.sh"

[[ -d "${thmbDir}" ]] || mkdir -p "${thmbDir}"
[[ -d "${dcolDir}" ]] || mkdir -p "${dcolDir}"
[[ -d "${cacheDir}/landing" ]] || mkdir -p "${cacheDir}/landing"

if [[ -n "${dcolCurve}" ]] && [[ "${dcolCurve}" =~ ^([0-9]+[[:space:]][0-9]+\\n){8}[0-9]+[[:space:]][0-9]+$ ]]; then
    echo ":: dcol --custom \"${dcolCurve}\""
else
    dcolCurve="32 50\n42 46\n49 40\n56 39\n64 38\n76 37\n90 33\n94 29\n100 20"
fi
export dcolCurve

#// define functions

fn_wallcache()
{
    local x_hash="${1}" x_wall="${2}"
    local thmb="${thmbDir}/${x_hash}" dcol="${dcolDir}/${x_hash}" lines=0

    [[ -e "${thmb}.thmb" ]] || magick "${x_wall}[0]" -strip -resize 1000 -gravity center -extent 1000 -quality 90 "${thmb}.thmb"
    [[ -e "${thmb}.sqre" ]] || magick "${x_wall}[0]" -strip -thumbnail 500x500^ -gravity center -extent 500x500 "${thmb}.sqre"
    [[ -e "${thmb}.blur" ]] || magick "${x_wall}[0]" -strip -scale 10% -blur 0x3 -resize 100% "${thmb}.blur"
    if [[ ! -e "${thmb}.quad" ]]; then
        magick "${thmb}.sqre" \( -size 500x500 xc:white -fill "rgba(0,0,0,0.7)" -draw "polygon 400,500 500,500 500,0 450,0" -fill black -draw "polygon 500,500 500,0 450,500" \) -alpha Off -compose CopyOpacity -composite "${thmb}.png" &&
            mv "${thmb}.png" "${thmb}.quad"
    fi

    [[ -f "${dcol}.dcol" ]] && lines=$(wc -l < "${dcol}.dcol")
    if [[ ! -f "${dcol}.dcol" || "${lines}" -ne 89 ]]; then
        "${scrDir}/dcolgen.sh" --custom "${dcolCurve}" "${thmb}.thmb" "${dcol}" &>/dev/null
    fi
}

fn_wallcache_force()
{
    local x_hash="${1}" x_wall="${2}"
    local thmb="${thmbDir}/${x_hash}" dcol="${dcolDir}/${x_hash}"

    magick "${x_wall}[0]" -strip -resize 1000 -gravity center -extent 1000 -quality 90 "${thmb}.thmb"
    magick "${x_wall}[0]" -strip -thumbnail 500x500^ -gravity center -extent 500x500 "${thmb}.sqre"
    magick "${x_wall}[0]" -strip -scale 10% -blur 0x3 -resize 100% "${thmb}.blur"
    magick "${thmb}.sqre" \( -size 500x500 xc:white -fill "rgba(0,0,0,0.7)" -draw "polygon 400,500 500,500 500,0 450,0" -fill black -draw "polygon 500,500 500,0 450,500" \) -alpha Off -compose CopyOpacity -composite "${thmb}.png" &&
        mv "${thmb}.png" "${thmb}.quad"
    "${scrDir}/dcolgen.sh" --custom "${dcolCurve}" "${thmb}.thmb" "${dcol}" &>/dev/null
}

export -f fn_wallcache
export -f fn_wallcache_force

#// evaluate options

mode=""
while getopts "w:f" option; do
    case $option in
    w ) # generate cache for input wallpaper
        if [[ -z "${OPTARG}" || ! -f "${OPTARG}" ]]; then
            echo "Error: Input wallpaper \"${OPTARG}\" not found!" >&2
            exit 1
        fi
        cacheIn="${OPTARG}"
        ;;
    f ) # full cache rebuild
        mode="_force"
        ;;
    * ) # invalid option
        echo "... invalid option ..."
        echo "$(basename "${0}") -[option]"
        echo "w : generate cache for input wallpaper"
        echo "f : full cache rebuild"
        exit 1 ;;
    esac
done

#// generate cache

wallPathArray=("${cacheIn}")
wallPathArray+=("${wallAddCustomPath[@]}")
get_hashmap "${wallPathArray[@]}"
parallel --bar --link "fn_wallcache${mode}" ::: "${wallHash[@]}" ::: "${wallList[@]}"
exit 0
