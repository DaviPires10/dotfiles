#!/usr/bin/env bash
#|---/ /+---------------------------------------------+---/ /|#
#|--/ /-| Script to generate color palette from image |--/ /-|#
#|-/ /--| Prasanth Rangan                             |-/ /--|#
#|/ /---+---------------------------------------------+/ /---|#

#// accent color profile

colorProfile="default"
dcolCurve="32 50\n42 46\n49 40\n56 39\n64 38\n76 37\n90 33\n94 29\n100 20"
sortMode="auto"

while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--vibrant)
            colorProfile="vibrant"
            dcolCurve="18 99\n32 97\n48 95\n55 90\n70 80\n80 70\n88 60\n94 40\n99 24"
            ;;
        -p|--pastel)
            colorProfile="pastel"
            dcolCurve="10 99\n17 66\n24 49\n39 41\n51 37\n58 34\n72 30\n84 26\n99 22"
            ;;
        -m|--mono)
            colorProfile="mono"
            dcolCurve="10 0\n17 0\n24 0\n39 0\n51 0\n58 0\n72 0\n84 0\n99 0"
            ;;
        -c|--custom)
            shift
            if [[ -n "${1}" && "${1}" =~ ^([0-9]+[[:space:]][0-9]+\\n){8}[0-9]+[[:space:]][0-9]+$ ]]; then
                colorProfile="custom"
                dcolCurve="${1}"
            else
                echo "Error: Custom color curve format is incorrect ${1}" >&2
                exit 1
            fi
            ;;
        -d|--dark)
            sortMode="dark"
            ;;
        -l|--light)
            sortMode="light"
            ;;
        *) break ;;
    esac
    shift
done

#// set variables

imgFile="${1:-}"
colorCount=4
fuzzPct=70
rawFile="${2:-"${imgFile}"}.mpc"
outFile="${2:-"${imgFile}"}.dcol"
cacheFile="${2:-"${imgFile}"}.cache"

#// color modulations

pryDarkBri=116
pryDarkSat=110
pryDarkHue=88
pryLightBri=100
pryLightSat=100
pryLightHue=114
txtDarkBri=188
txtLightBri=16

#// input image validation

if [[ -z "${imgFile}" || ! -f "${imgFile}" ]]; then
    echo "Error: Input file not found!" >&2
    exit 1
fi

if ! magick -ping "${imgFile}" -format "%t" info: &>/dev/null; then
    echo "Error: Unsupported image format ${imgFile}" >&2
    exit 1
fi

printf 'dcol %s profile :: %s :: Colors %s :: Fuzzy %s :: "%s"\n' \
    "${colorProfile}" "${sortMode}" "${colorCount}" "${fuzzPct}" "${outFile}"
cacheDir="${cacheDir:-$HOME/.cache/hyde}"
mkdir -p "${cacheDir}/${cacheThm:-}"
mkdir -p "$(dirname "${outFile}")"
: > "${outFile}"

#// define functions

rgb_negative() {
    local inCol="${1:-000000}"
    local r=${inCol:0:2} g=${inCol:2:2} b=${inCol:4:2}
    printf '%02X%02X%02X' \
        $((255 - 16#$r)) \
        $((255 - 16#$g)) \
        $((255 - 16#$b))
}

rgba_convert() {
    local inCol="${1:-000000}"
    local r=${inCol:0:2} g=${inCol:2:2} b=${inCol:4:2}
    printf 'rgba(%d,%d,%d,\1341)\n' "$((16#$r))" "$((16#$g))" "$((16#$b))"
}

fx_brightness() {
    local fxb
    fxb=$(magick "${1}" -colorspace gray -format "%[fx:mean]" info:)
    awk -v fxb="${fxb}" 'BEGIN {exit !(fxb < 0.5)}'
}

#// quantize raw primary colors

mapfile -t dcolRaw < <(
    magick -quiet -regard-warnings "${imgFile}[0]" -alpha off +repage "${rawFile}" || exit 1
    magick "${rawFile}" -depth 8 -fuzz "${fuzzPct}%" +dither -kmeans "${colorCount}" -depth 8 -format "%c" histogram:info: |
        sed -n 's/^[ ]*\(.*\):.*[#]\([0-9a-fA-F]*\) .*$/\1,\2/p' |
        sort -r -n -k 1 -t ","
)

if [[ ${#dcolRaw[@]} -lt ${colorCount} ]]; then
    printf 'RETRYING :: distinct colors %s is less than %s palette color...\n' "${#dcolRaw[@]}" "${colorCount}"
    mapfile -t dcolRaw < <(
        magick "${rawFile}" -depth 8 -fuzz "${fuzzPct}%" +dither -kmeans $((colorCount + 2)) -depth 8 -format "%c" histogram:info: |
            sed -n 's/^[ ]*\(.*\):.*[#]\([0-9a-fA-F]*\) .*$/\1,\2/p' |
            sort -r -n -k 1 -t ","
    )
fi

#// sort colors based on image brightness

if [[ "${sortMode}" == "auto" ]]; then
    if fx_brightness "${rawFile}"; then
        sortMode="dark"
    else
        sortMode="light"
    fi
fi

printf 'dcol_mode="%s"\n' "${sortMode}" >> "${outFile}"

if [[ "${sortMode}" == "light" ]]; then
    mapfile -t dcolHex < <(printf '%s\n' "${dcolRaw[@]:0:${colorCount}}" | awk -F ',' '{print $2}' | sort -r)
else
    mapfile -t dcolHex < <(printf '%s\n' "${dcolRaw[@]:0:${colorCount}}" | awk -F ',' '{print $2}' | sort)
fi

greyCheck=$(magick "${rawFile}" -colorspace HSL -channel g -separate +channel -format "%[fx:mean]" info:)
if awk -v g="${greyCheck}" 'BEGIN {exit !(g < 0.12)}'; then
    dcolCurve="10 0\n17 0\n24 0\n39 0\n51 0\n58 0\n72 0\n84 0\n99 0"
fi

sort_curve() {
    if [[ "${sortMode}" == "light" ]]; then
        sort -n -r
    else
        sort -n
    fi
}

#// loop for derived colors

{
for (( i=0; i<colorCount; i++ )); do

    #// generate missing primary colors

    if [[ -z "${dcolHex[i]}" ]]; then
        prev="${dcolHex[i-1]:-000000}"
        if fx_brightness "xc:#${prev}"; then
            modBri=$pryDarkBri
            modSat=$pryDarkSat
            modHue=$pryDarkHue
        else
            modBri=$pryLightBri
            modSat=$pryLightSat
            modHue=$pryLightHue
        fi

        printf 'dcol_pry%d :: regen missing color\n' "$((i + 1))"
        dcolHex[i]=$(magick xc:"#${prev}" -depth 8 -normalize -modulate "${modBri},${modSat},${modHue}" -depth 8 -format "%c" histogram:info: | sed -n 's/^[ ]*\(.*\):.*[#]\([0-9a-fA-F]*\) .*$/\2/p')
    fi

    printf 'dcol_pry%d="%s"\n' "$((i + 1))" "${dcolHex[i]}"
    printf 'dcol_pry%d_rgba="%s"\n' "$((i + 1))" "$(rgba_convert "${dcolHex[i]}")"

    #// generate primary text colors

    nTxt=$(rgb_negative "${dcolHex[i]}")

    if fx_brightness "xc:#${dcolHex[i]}"; then
        modBri=$txtDarkBri
    else
        modBri=$txtLightBri
    fi

    tcol=$(magick xc:"#${nTxt}" -depth 8 -normalize -modulate "${modBri},10,100" -depth 8 -format "%c" histogram:info: | sed -n 's/^[ ]*\(.*\):.*[#]\([0-9a-fA-F]*\) .*$/\2/p')
    printf 'dcol_txt%d="%s"\n' "$((i + 1))" "${tcol}"
    printf 'dcol_txt%d_rgba="%s"\n' "$((i + 1))" "$(rgba_convert "${tcol}")"

    #// generate accent colors

    xHue=$(magick xc:"#${dcolHex[i]}" -colorspace HSB -format "%c" histogram:info: | awk -F '[hsb(,]' '{print $2}')
    acnt=1

    while read -r xBri xSat; do
        acol=$(magick xc:"hsb(${xHue},${xSat}%,${xBri}%)" -depth 8 -format "%c" histogram:info: | sed -n 's/^[ ]*\(.*\):.*[#]\([0-9a-fA-F]*\) .*$/\2/p')
        printf 'dcol_%dxa%d="%s"\n' "$((i + 1))" "${acnt}" "${acol}"
        printf 'dcol_%dxa%d_rgba="%s"\n' "$((i + 1))" "${acnt}" "$(rgba_convert "${acol}")"
        acnt=$((acnt + 1))
    done < <(printf '%b\n' "${dcolCurve}" | sort_curve)

done
} >> "${outFile}"

#// cleanup temp cache

rm -f "${rawFile}" "${cacheFile}"
