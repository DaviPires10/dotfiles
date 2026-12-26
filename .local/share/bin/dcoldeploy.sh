#!/usr/bin/env bash

#// set variables

scrDir="$(dirname "$(realpath "$0")")"
source "${scrDir}/globalcontrol.sh"
imgFile="${1:-}"

#// validate input

if [[ -z "${imgFile}" || ! -f "${imgFile}" ]]; then
    echo "Error: Input wallpaper not found!" >&2
    exit 1
fi
dcolOut="${dcolDir}/$(set_hash "${imgFile}").dcol"

if [[ ! -f "${dcolOut}" ]]; then
    "${scrDir}/swwwallcache.sh" -w "${imgFile}" &>/dev/null
fi

set -a
source "${dcolOut}"
set +a
if [[ "${dcol_mode}" == "dark" ]]; then
    dcol_invt="light"
else
    dcol_invt="dark"
fi

#// build sed expressions for the template placeholder rotation.
#// invert=1 rotates the 4 primary slots (1<->4, 2<->3) and the 9 accents (1<->9 ...).

build_dcol_exprs()
{
    local invert="$1" i j k target
    local -n out_exprs="$2"
    local mode="${dcol_mode}"

    out_exprs=()
    [[ "${invert}" -eq 1 ]] && mode="${dcol_invt}"
    out_exprs+=("s/<dcol_mode>/${mode}/g")

    for i in 1 2 3 4; do
        if [[ "${invert}" -eq 1 ]]; then
            j=$((5 - i))
        else
            j=${i}
        fi

        target="dcol_pry${j}"
        out_exprs+=("s/<dcol_pry${i}>/${!target}/g")
        target="dcol_pry${j}_rgba"
        out_exprs+=("s/<dcol_pry${i}_rgba(\\([^)]*\\))>/${!target}/g")
        target="dcol_txt${j}"
        out_exprs+=("s/<dcol_txt${i}>/${!target}/g")
        target="dcol_txt${j}_rgba"
        out_exprs+=("s/<dcol_txt${i}_rgba(\\([^)]*\\))>/${!target}/g")

        for k in {1..9}; do
            local src="$k" dst
            if [[ "${invert}" -eq 1 ]]; then
                dst=$((10 - k))
            else
                dst=${k}
            fi
            target="dcol_${j}xa${dst}"
            out_exprs+=("s/<dcol_${i}xa${src}>/${!target}/g")
            target="dcol_${j}xa${dst}_rgba"
            out_exprs+=("s/<dcol_${i}xa${src}_rgba(\\([^)]*\\))>/${!target}/g")
        done
    done
}

#// deploy dcol colors

deploy_dcol()
{
    local tplt="${1:-}"
    [[ -n "${tplt}" && -f "${tplt}" ]] || return 0
    local target appexe
    IFS='|' read -r target appexe _ < <(head -n1 "${tplt}")
    eval target="${target}"
    [[ -n "${target}" ]] || return 0
    if [[ ! -d "$(dirname "${target}")" ]]; then
        echo "[skip: no dir] \"${target}\""
        return 0
    fi

    sed '1d' "${tplt}" > "${target}"

    local invert=0
    if [[ ( "${enableWallDcol}" -eq 2 && "${dcol_mode}" == "light" ) || ( "${enableWallDcol}" -eq 3 && "${dcol_mode}" == "dark" ) ]]; then
        invert=1
    fi

    local -a exprs sed_args
    build_dcol_exprs "${invert}" exprs
    for e in "${exprs[@]}"; do
        sed_args+=(-e "${e}")
    done
    sed -i "${sed_args[@]}" "${target}"

    [[ -z "${appexe}" ]] || bash -c "${appexe}"
}

export -f deploy_dcol
export -f build_dcol_exprs

#// switch theme <//> wall based colors

if [[ "${enableWallDcol}" -eq 0 && "${reload_flag:-0}" -eq 1 ]]; then
    parallel deploy_dcol ::: "${deployList[@]}"
elif [[ "${enableWallDcol}" -gt 0 ]]; then
    echo ":: deploying dcol colors :: ${dcol_mode} wallpaper detected"
    for tpl in "${dcolTpls[@]}"; do
        [[ -f "${tpl}" ]] && deploy_dcol "${tpl}"
    done
fi
