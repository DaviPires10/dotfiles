#!/usr/bin/env bash

# Set variables
scrDir=$(dirname "$(realpath "$0")")
source "$scrDir/globalcontrol.sh"
roconf="${confDir}/rofi/clipboard.rasi"
favoritesFile="${HOME}/.cliphist_favorites"

# Set rofi scaling
[[ "${rofiScale}" =~ ^[0-9]+$ ]] || rofiScale=11
r_scale="configuration {font: \"JetBrainsMono Nerd Font ${rofiScale}\";}"

rofi_dmenu() {
    rofi -i -dmenu -theme-str "${1}" -theme-str "${r_scale}" -config "${roconf}"
}

copy_to_clipboard() {
    if [[ -n "${WAYLAND_DISPLAY}" ]]; then
        wl-copy
    else
        xclip -selection clipboard
    fi
}

notify() {
    notify-send -e -a "Clipboard" -h string:x-quickshell-skip-history:1 "$@"
}

# Populate favorites/decoded_lines arrays from the favorites file.
load_favorites() {
    local favorite decoded
    favorites=()
    decoded_lines=()
    [[ -s "${favoritesFile}" ]] || return 1
    mapfile -t favorites < "${favoritesFile}"
    for favorite in "${favorites[@]}"; do
        decoded=$(printf '%s\n' "${favorite}" | base64 --decode 2>/dev/null)
        decoded_lines+=("${decoded//$'\n'/ }")
    done
    [[ ${#favorites[@]} -gt 0 ]]
}

# Returns: 0 = selected, 1 = cancelled, 2 = no favorites, 3 = not found.
pick_favorite() {
    local placeholder="$1" choice index
    load_favorites || return 2
    choice=$(printf '%s\n' "${decoded_lines[@]}" | rofi_dmenu "entry { placeholder: \"${placeholder}\";}")
    [[ -n "${choice}" ]] || return 1
    index=$(printf '%s\n' "${decoded_lines[@]}" | grep -nxF -- "${choice}" | head -n1 | cut -d: -f1)
    [[ -n "${index}" ]] || return 3
    printf '%s' "${favorites[$((index - 1))]}"
}

# Show main menu if no arguments are passed
if [[ $# -eq 0 ]]; then
    main_action=$(printf '%s\n' "History" "Delete" "View Favorites" "Manage Favorites" "Clear History" | rofi_dmenu 'entry { placeholder: "Choose action";}')
else
    main_action="History"
fi

case "${main_action}" in
"History")
    selected_item=$(cliphist list | rofi_dmenu 'entry { placeholder: "History...";}')
    if [[ -n "${selected_item}" ]]; then
        printf '%s\n' "${selected_item}" | cliphist decode | copy_to_clipboard
        notify "Copied to clipboard"
    fi
    ;;
"Delete")
    selected_item=$(cliphist list | rofi_dmenu 'entry { placeholder: "Delete...";}')
    if [[ -n "${selected_item}" ]]; then
        printf '%s\n' "${selected_item}" | cliphist delete
        notify "Deleted from history"
    fi
    ;;
"View Favorites")
    if encoded_favorite=$(pick_favorite "View Favorites"); then
        printf '%s' "${encoded_favorite}" | base64 --decode | copy_to_clipboard
        notify "Favorite copied to clipboard"
    else
        case $? in
            2) notify "No favorites" "Save items from history to use them here" ;;
            3) notify "Favorite not found" "Selected item is no longer saved" ;;
        esac
    fi
    ;;
"Manage Favorites")
    manage_action=$(printf '%s\n' "Add to Favorites" "Delete from Favorites" "Clear All Favorites" | rofi_dmenu 'entry { placeholder: "Manage Favorites";}')
    case "${manage_action}" in
    "Add to Favorites")
        item=$(cliphist list | rofi_dmenu 'entry { placeholder: "Add to Favorites...";}')
        if [[ -n "${item}" ]]; then
            encoded_item=$(printf '%s\n' "${item}" | cliphist decode | base64 -w 0)
            if grep -Fxq -- "${encoded_item}" "${favoritesFile}" 2>/dev/null; then
                notify "Already in favorites" "No changes made"
            else
                printf '%s\n' "${encoded_item}" >> "${favoritesFile}"
                notify "Added to favorites"
            fi
        fi
        ;;
    "Delete from Favorites")
        if encoded_favorite=$(pick_favorite "Remove from Favorites..."); then
            if [[ $(wc -l < "${favoritesFile}") -eq 1 ]]; then
                : > "${favoritesFile}"
            else
                grep -vF -x -- "${encoded_favorite}" "${favoritesFile}" > "${favoritesFile}.tmp" && mv "${favoritesFile}.tmp" "${favoritesFile}"
            fi
            notify "Removed from favorites"
        else
            case $? in
                2) notify "No favorites" "Nothing to remove" ;;
                3) notify "Favorite not found" "Selected item is no longer saved" ;;
            esac
        fi
        ;;
    "Clear All Favorites")
        if [[ -s "${favoritesFile}" ]]; then
            confirm=$(printf '%s\n' "Yes" "No" | rofi_dmenu 'entry { placeholder: "Clear All Favorites?";}')
            if [[ "${confirm}" == "Yes" ]]; then
                : > "${favoritesFile}"
                notify "All favorites deleted"
            fi
        else
            notify "No favorites" "Nothing to delete"
        fi
        ;;
    *)
        echo "Invalid action"
        exit 1
        ;;
    esac
    ;;
"Clear History")
    confirm=$(printf '%s\n' "Yes" "No" | rofi_dmenu 'entry { placeholder: "Clear Clipboard History?";}')
    if [[ "${confirm}" == "Yes" ]]; then
        cliphist wipe
        notify "Clipboard history cleared"
    fi
    ;;
*)
    echo "Invalid action"
    exit 1
    ;;
esac
