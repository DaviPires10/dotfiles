#!/usr/bin/env bash

#// hyde envs
export confDir="${XDG_CONFIG_HOME:-$HOME/.config}"
export hydeConfDir="${confDir}/hyde"
export cacheDir="$HOME/.cache/hyde"
export thmbDir="${cacheDir}/thumbs"
export dcolDir="${cacheDir}/dcols"
export hashMech="sha1sum"

# HyDE config/cache directories may not exist yet on a fresh checkout.
mkdir -p "${hydeConfDir}" "${cacheDir}" "${thmbDir}" "${dcolDir}"

get_hashmap()
{
    wallHash=()
    wallList=()
    local skipStrays=0 verboseMap=0 wallSource hashMap hash image

    for wallSource in "$@"; do
        [[ -z "${wallSource}" ]] && continue
        [[ "${wallSource}" == "--skipstrays" ]] && skipStrays=1 && continue
        [[ "${wallSource}" == "--verbose" ]] && verboseMap=1 && continue

        hashMap=$(find "${wallSource}" -type f \( -iname "*.gif" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) -exec "${hashMech}" {} + 2>/dev/null | sort -k2)
        if [[ -z "${hashMap}" ]]; then
            echo "WARNING: No image found in \"${wallSource}\"" >&2
            continue
        fi

        while read -r hash image; do
            [[ -n "${hash}" ]] || continue
            wallHash+=("${hash}")
            wallList+=("${image}")
        done <<< "${hashMap}"
    done

    if [[ ${#wallList[@]} -eq 0 ]]; then
        if [[ ${skipStrays} -eq 1 ]]; then
            return 1
        fi
        echo "ERROR: No image found in any source" >&2
        exit 1
    fi

    if [[ ${verboseMap} -eq 1 ]]; then
        echo "// Hash Map //"
        for indx in "${!wallHash[@]}"; do
            echo ":: \${wallHash[${indx}]}=\"${wallHash[indx]}\" :: \${wallList[${indx}]}=\"${wallList[indx]}\""
        done
    fi
}

[[ -f "${hydeConfDir}/hyde.conf" ]] && source "${hydeConfDir}/hyde.conf"

case "${enableWallDcol}" in
    0|1|2|3) ;;
    *) enableWallDcol=0 ;;
esac

export wallbashDir="${hydeConfDir}/wallbash"
export enableWallDcol

# I still need a way to make it dynamic
export border="10"
export width="0"

#// extra fns

pkg_installed()
{
    local pkgIn=$1
    if pacman -Qi "${pkgIn}" &>/dev/null; then
        return 0
    elif pacman -Qi flatpak &>/dev/null && flatpak info "${pkgIn}" &>/dev/null; then
        return 0
    elif command -v "${pkgIn}" &>/dev/null; then
        return 0
    else
        return 1
    fi
}

get_aurhlpr()
{
    if pkg_installed yay; then
        aurhlpr="yay"
    elif pkg_installed paru; then
        aurhlpr="paru"
    fi
}

set_conf()
{
    local varName="${1}"
    local varData="${2}"
    mkdir -p "${hydeConfDir}"
    touch "${hydeConfDir}/hyde.conf"

    if grep -q "^${varName}=" "${hydeConfDir}/hyde.conf"; then
        sed -i "/^${varName}=/c${varName}=\"${varData}\"" "${hydeConfDir}/hyde.conf"
    else
        echo "${varName}=\"${varData}\"" >> "${hydeConfDir}/hyde.conf"
    fi
}

set_hash()
{
    local hashImage="${1}"
    "${hashMech}" "${hashImage}" | awk '{print $1}'
}
