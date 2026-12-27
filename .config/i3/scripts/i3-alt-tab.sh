#!/usr/bin/env bash
# Cycle focus between normal windows on the focused workspace.
# Exits fullscreen on the current window before moving focus so Alt+Tab works
# from fullscreen applications too.

direction="${1:-next}"
case "${direction}" in
next | prev) ;;
*)
    echo "usage: i3-alt-tab.sh <next|prev>" >&2
    exit 2
    ;;
esac

tree="$(i3-msg -t get_tree)"
workspace="$(i3-msg -t get_workspaces | jq -r 'first(.[] | select(.focused == true) | .name) // empty')"
if [[ -z "${workspace}" ]]; then
    exit 0
fi

mapfile -t windows < <(jq -r --arg ws "${workspace}" '
    .. | objects | select(.type == "workspace" and .name == $ws) |
    .. | objects | select(.type == "con" and .window != null) |
    .window
' <<<"${tree}")

if ((${#windows[@]} == 0)); then
    exit 0
fi

read -r focused_win fullscreen < <(jq -r '
    [.. | objects | select(.focused == true and .window != null) | [.window, (.fullscreen_mode // 0)]]
    | first // [null, 0] | @tsv
' <<<"${tree}")

[[ "${focused_win}" == "null" ]] && focused_win=""

count=${#windows[@]}
index=-1
if [[ -n "${focused_win}" ]]; then
    for i in "${!windows[@]}"; do
        if [[ "${windows[$i]}" == "${focused_win}" ]]; then
            index="${i}"
            break
        fi
    done
fi

if ((index < 0)); then
    if [[ "${direction}" == "prev" ]]; then
        target_index=$((count - 1))
    else
        target_index=0
    fi
elif [[ "${direction}" == "prev" ]]; then
    target_index=$(((index - 1 + count) % count))
else
    target_index=$(((index + 1) % count))
fi

target_win="${windows[$target_index]}"
if [[ "${target_win}" == "${focused_win}" ]]; then
    exit 0
fi

if [[ -n "${focused_win}" && "${fullscreen}" != "0" ]]; then
    i3-msg "[id=${focused_win}] fullscreen disable" >/dev/null
fi

i3-msg "[id=${target_win}] focus" >/dev/null
