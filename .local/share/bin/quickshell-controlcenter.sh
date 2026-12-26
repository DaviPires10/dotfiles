#!/usr/bin/env bash
# Control center backend for the Quickshell X11 shell.
# snapshot prints tab-separated records; every action prints "ok<TAB>message"
# on success or a human message on stderr with a non-zero exit.

set -u

scr_dir="$(dirname "$(realpath "$0")")"
keybind_file="${XDG_CONFIG_HOME:-$HOME/.config}/i3/keybinds.conf"

shopt -s extglob

# Assignment-only variant avoids the per-field fork of $(clean ...).
cleanvar() {
    local __out="${2:-}"
    __out="${__out//$'\t'/ }"
    __out="${__out//$'\r'/ }"
    __out="${__out//$'\n'/ }"
    __out="${__out//+([[:space:]])/ }"
    __out="${__out#"${__out%%[![:space:]]*}"}"
    __out="${__out%"${__out##*[![:space:]]}"}"
    printf -v "$1" '%s' "$__out"
}

clean() {
    local __cleaned
    cleanvar __cleaned "${1:-}"
    printf '%s' "$__cleaned"
}

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

ok() {
    printf 'ok\t%s\n' "$(clean "$1")"
}

need_arg() {
    [[ -n "${1:-}" ]] || fail "missing argument: $2"
}

clamp_percent() {
    local v="${1:-}"
    [[ "$v" =~ ^[0-9]+$ ]] || fail "invalid percentage: $v"
    (( v < 0 )) && v=0
    (( v > 100 )) && v=100
    printf '%s\n' "$v"
}

wifi_state() {
    timeout 3 nmcli radio wifi 2>/dev/null | head -n1
}

wifi_active_device() {
    timeout 3 nmcli -t -f DEVICE,TYPE,STATE device status 2>/dev/null |
        awk -F: '$2 == "wifi" && $3 ~ /^connected/ { print $1; exit }'
}

cmd_snapshot() {
    local wifi_on=0 wifi_ssid="" wifi_dev="" line inuse ssid signal security
    local bt_power="no" bt_disc="no"
    local default_sink default_source sink_vol source_vol
    local brightness_val="" touchpad_enabled=0
    local c_wifi_ssid c_wifi_dev c_ssid c_security c_name c_sink c_desc c_source
    local c_default_sink c_sink_desc c_default_source c_source_desc c_key c_desc_txt c_host c_user
    local c_bt_name

    # --- Wi-Fi ---
    [[ "$(wifi_state)" == "enabled" ]] && wifi_on=1
    wifi_dev="$(timeout 3 nmcli -t -f DEVICE,TYPE,STATE device status 2>/dev/null |
        awk -F: '$2 == "wifi" { print $1; exit }')"

    declare -A saved=()
    while IFS= read -r line; do
        [[ -n "$line" ]] && saved["$line"]=1
    done < <(timeout 3 nmcli -t -f NAME,TYPE connection show 2>/dev/null |
        awk -F: '$2 == "802-11-wireless" { print $1 }')

    declare -A seen_signal=() seen_security=() seen_active=() ssid_order=()
    if [[ "$wifi_on" == "1" ]]; then
        while IFS= read -r line; do
            [[ -n "$line" ]] || continue
            line="${line//\\:/$'\x1e'}"
            IFS=: read -r inuse ssid signal security <<<"$line"
            ssid="${ssid//$'\x1e'/':'}"
            security="${security//$'\x1e'/':'}"
            [[ -n "$ssid" ]] || continue
            [[ "$signal" =~ ^[0-9]+$ ]] || signal=0
            local active=0
            [[ "$inuse" == *"*"* ]] && active=1
            if [[ -z "${seen_signal[$ssid]:-}" ]] || (( signal > seen_signal[$ssid] )); then
                seen_signal["$ssid"]=$signal
                ssid_order["$ssid"]=1
                [[ "$active" == "1" ]] && seen_active["$ssid"]=1 || seen_active["$ssid"]="${seen_active[$ssid]:-0}"
                if [[ -n "$security" && "$active" == "1" ]]; then
                    seen_security["$ssid"]="$security"
                elif [[ -z "${seen_security[$ssid]:-}" ]]; then
                    seen_security["$ssid"]="$security"
                fi
                if [[ "$active" == "1" ]]; then
                    seen_active["$ssid"]=1
                    wifi_ssid="$ssid"
                elif [[ -z "${seen_active[$ssid]:-}" ]]; then
                    seen_active["$ssid"]=0
                fi
            elif [[ "$active" == "1" ]]; then
                seen_active["$ssid"]=1
                wifi_ssid="$ssid"
                seen_security["$ssid"]="$security"
            fi
        done < <(timeout 6 nmcli -t --escape yes -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan no 2>/dev/null)
    fi

    cleanvar c_wifi_ssid "$wifi_ssid"
    cleanvar c_wifi_dev "$wifi_dev"
    printf 'wifi\t%s\t%s\t%s\n' "$wifi_on" "$c_wifi_ssid" "$c_wifi_dev"

    for ssid in "${!ssid_order[@]}"; do
        local is_saved=0
        [[ -n "${saved[$ssid]:-}" ]] && is_saved=1
        cleanvar c_ssid "$ssid"
        cleanvar c_security "${seen_security[$ssid]:-}"
        printf 'network\t%s\t%s\t%s\t%s\t%s\n' \
            "${seen_active[$ssid]:-0}" "$c_ssid" \
            "${seen_signal[$ssid]:-0}" "$c_security" "$is_saved"
    done

    # --- Bluetooth ---
    local bt_show
    bt_show="$(timeout 3 bluetoothctl show 2>/dev/null)"
    [[ "$bt_show" =~ Powered:\ yes ]] && bt_power="yes"
    [[ "$bt_show" =~ Discovering:\ yes ]] && bt_disc="yes"
    printf 'bluetooth\t%s\t%s\n' "$([[ "$bt_power" == "yes" ]] && echo 1 || echo 0)" \
        "$([[ "$bt_disc" == "yes" ]] && echo 1 || echo 0)"

    while IFS= read -r line; do
        [[ "$line" == Device\ * ]] || continue
        local mac name info paired=0 connected=0 info_name
        read -r _ mac name <<<"$line"
        [[ "$mac" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]] || continue
        info="$(timeout 2 bluetoothctl info "$mac" 2>/dev/null)"
        [[ "$info" =~ Paired:\ yes ]] && paired=1
        [[ "$info" =~ Connected:\ yes ]] && connected=1
        info_name=""
        while IFS= read -r info_line; do
            if [[ "$info_line" =~ ^[[:space:]]*Name:[[:space:]]*(.*)$ ]]; then
                info_name="${BASH_REMATCH[1]}"
                break
            fi
        done <<<"$info"
        [[ -n "$info_name" ]] && name="$info_name"
        cleanvar c_bt_name "$name"
        printf 'bt\t%s\t%s\t%s\t%s\n' "$mac" "$c_bt_name" "$paired" "$connected"
    done < <(timeout 3 bluetoothctl devices 2>/dev/null)

    # --- Audio ---
    default_sink="$(pactl get-default-sink 2>/dev/null)"
    default_source="$(pactl get-default-source 2>/dev/null)"

    local vol_sink=0 muted_sink=0 vol_source=0 muted_source=0
    sink_vol="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)"
    if [[ -n "$sink_vol" ]]; then
        vol_sink="$(awk '{ v = $2 * 100; printf "%d", v + 0.5 }' <<<"$sink_vol")"
        [[ "$sink_vol" == *MUTED* ]] && muted_sink=1
    fi
    source_vol="$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)"
    if [[ -n "$source_vol" ]]; then
        vol_source="$(awk '{ v = $2 * 100; printf "%d", v + 0.5 }' <<<"$source_vol")"
        [[ "$source_vol" == *MUTED* ]] && muted_source=1
    fi

    local sink_json sink_desc="" source_desc=""
    sink_json="$(timeout 3 pactl -f json list sinks 2>/dev/null)"
    if [[ -n "$sink_json" && -n "$default_sink" ]]; then
        local sink_rows
        sink_rows="$(jq -r --arg n "$default_sink" '.[] | select(.name == $n) | .description // ""' <<<"$sink_json" 2>/dev/null | head -n1)"
        sink_desc="$sink_rows"
        while IFS=$'\t' read -r name desc; do
            [[ -n "$name" ]] || continue
            cleanvar c_sink "$name"
            cleanvar c_desc "$desc"
            printf 'sink\t%s\t%s\t%s\n' "$c_sink" "$c_desc" \
                "$([[ "$name" == "$default_sink" ]] && echo 1 || echo 0)"
        done < <(jq -r '.[] | [.name, (.description // .name)] | @tsv' <<<"$sink_json" 2>/dev/null)
    fi

    local source_json
    source_json="$(timeout 3 pactl -f json list sources 2>/dev/null)"
    if [[ -n "$source_json" && -n "$default_source" ]]; then
        source_desc="$(jq -r --arg n "$default_source" '.[] | select(.name == $n) | .description // ""' <<<"$source_json" 2>/dev/null | head -n1)"
        while IFS=$'\t' read -r name desc; do
            [[ -n "$name" ]] || continue
            [[ "$name" == *.monitor ]] && continue
            cleanvar c_source "$name"
            cleanvar c_desc "$desc"
            printf 'source\t%s\t%s\t%s\n' "$c_source" "$c_desc" \
                "$([[ "$name" == "$default_source" ]] && echo 1 || echo 0)"
        done < <(jq -r '.[] | select(.properties["device.class"] != "monitor") | [.name, (.description // .name)] | @tsv' <<<"$source_json" 2>/dev/null)
    fi

    cleanvar c_default_sink "$default_sink"
    cleanvar c_sink_desc "$sink_desc"
    cleanvar c_default_source "$default_source"
    cleanvar c_source_desc "$source_desc"
    printf 'audio\t%s\t%s\t%s\t%s\n' "$vol_sink" "$muted_sink" "$c_default_sink" "$c_sink_desc"
    printf 'mic\t%s\t%s\t%s\t%s\n' "$vol_source" "$muted_source" "$c_default_source" "$c_source_desc"

    # --- Brightness ---
    brightness_val="$(timeout 2 brightnessctl -m 2>/dev/null |
        awk -F, 'NR == 1 { gsub(/%/, "", $4); print $4 }')"
    [[ "$brightness_val" =~ ^[0-9]+$ ]] || brightness_val=-1
    printf 'brightness\t%s\n' "$brightness_val"

    # --- Touchpad ---
    local tp_line tp_id
    tp_line="$(xinput list --short 2>/dev/null | grep -i touchpad | head -n1)"
    tp_id="$(grep -oE 'id=[0-9]+' <<<"$tp_line" | cut -d= -f2)"
    if [[ -n "$tp_id" ]]; then
        local enabled
        enabled="$(xinput list-props "$tp_id" 2>/dev/null |
            awk -F: '/Device Enabled/ { gsub(/[[:space:]]/, "", $2); print $2; exit }')"
        [[ "$enabled" == "1" ]] && touchpad_enabled=1
    fi
    printf 'touchpad\t%s\n' "$touchpad_enabled"

    # --- Keybinds ---
    if [[ -r "$keybind_file" ]]; then
        while IFS= read -r line; do
            [[ "$line" == bindsym\ * || "$line" == bindcode\ * ]] || continue
            line="${line//$'\t'/ }"
            local rest="${line#* }" desc="" key cmd next after first_after
            if [[ "$rest" == *" #"* ]]; then
                desc="${rest#* #}"
                rest="${rest%% #*}"
            fi
            while [[ "$rest" == -* ]]; do
                rest="${rest#* }"
            done
            key="${rest%% *}"
            rest="${rest#* }"
            # Some live binds separate the modifier combo and key with a space
            # (for example "$mod+Shift W exec ..."); fold it back for display.
            next="${rest%% *}"
            if [[ "$next" =~ ^[A-Za-z0-9]$ ]]; then
                after="${rest#* }"
                first_after="${after%% *}"
                case "$first_after" in
                exec | focus | workspace | move | kill | reload | restart | fullscreen | floating | layout | resize | split | border | exit | bar | mode | scratchpad | mark | unmark | rename | nop)
                    key="$key+$next"
                    rest="$after"
                    ;;
                esac
            fi
            cmd="$rest"
            [[ -n "$key" ]] || continue
            [[ "$line" == bindcode* ]] && key="code $key"
            key="${key//\$mod/Super}"
            key="${key//\$alt/Alt}"
            cleanvar c_desc_txt "$desc"
            if [[ -z "$c_desc_txt" ]]; then
                cleanvar c_desc_txt "$cmd"
            fi
            cleanvar c_key "$key"
            printf 'keybind\t%s\t%s\n' "$c_key" "$c_desc_txt"
        done < "$keybind_file"
    fi

    local host_raw user_raw
    host_raw="$(uname -n 2>/dev/null)"
    user_raw="$(id -un 2>/dev/null)"
    cleanvar c_host "$host_raw"
    cleanvar c_user "$user_raw"
    printf 'host\t%s\t%s\n' "$c_host" "$c_user"
}

# --- Wi-Fi actions ---

cmd_wifi_toggle() {
    if [[ "$(wifi_state)" == "enabled" ]]; then
        timeout 8 nmcli radio wifi off >/dev/null 2>&1 || fail "could not disable Wi-Fi"
        ok "Wi-Fi off"
    else
        timeout 8 nmcli radio wifi on >/dev/null 2>&1 || fail "could not enable Wi-Fi"
        ok "Wi-Fi on"
    fi
}

cmd_wifi_rescan() {
    timeout 10 nmcli device wifi rescan >/dev/null 2>&1
    status=$?
    if (( status != 0 )); then
        # A rescan request that is merely too soon reports an error; the list still exists.
        sleep 1
        [[ "$(wifi_state)" == "enabled" ]] || fail "Wi-Fi is disabled"
    fi
    ok "Scanning for networks"
}

cmd_wifi_connect() {
    local ssid="${1:-}" password="${2:-}"
    need_arg "$ssid" "network name"
    local out status
    if [[ -n "$password" ]]; then
        out="$(timeout 30 nmcli --wait 25 device wifi connect "$ssid" password "$password" 2>&1)"
        status=$?
    else
        out="$(timeout 30 nmcli --wait 25 device wifi connect "$ssid" 2>&1)"
        status=$?
    fi
    if (( status != 0 )); then
        local msg
        msg="$(clean "$out")"
        [[ -n "$msg" ]] || msg="could not connect to $ssid"
        [[ "$msg" == *"Error:"* ]] || msg="Error: $msg"
        fail "$msg"
    fi
    ok "Connected to $ssid"
}

cmd_wifi_disconnect() {
    local dev
    dev="$(wifi_active_device)"
    [[ -n "$dev" ]] || fail "no active Wi-Fi connection"
    timeout 10 nmcli device disconnect "$dev" >/dev/null 2>&1 || fail "could not disconnect $dev"
    ok "Disconnected"
}

# --- Bluetooth actions ---

bt_powered() {
    local show
    show="$(timeout 3 bluetoothctl show 2>/dev/null)"
    [[ "$show" =~ Powered:\ yes ]] && echo 1 || echo 0
}

valid_mac() {
    [[ "${1:-}" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]
}

cmd_bt_toggle() {
    if [[ "$(bt_powered)" == "1" ]]; then
        timeout 5 bluetoothctl power off >/dev/null 2>&1 || fail "could not power off Bluetooth"
        ok "Bluetooth off"
    else
        timeout 5 bluetoothctl power on >/dev/null 2>&1 || fail "could not power on Bluetooth"
        setsid bluetoothctl --timeout 10 scan on >/dev/null 2>&1 </dev/null &
        ok "Bluetooth on"
    fi
}

cmd_bt_scan() {
    [[ "$(bt_powered)" == "1" ]] || fail "Bluetooth is off"
    setsid bluetoothctl --timeout 10 scan on >/dev/null 2>&1 </dev/null &
    ok "Scanning for devices"
}

cmd_bt_connect() {
    local mac="${1:-}"
    need_arg "$mac" "device address"
    valid_mac "$mac" || fail "invalid device address"
    local out status
    out="$(timeout 15 bluetoothctl connect "$mac" 2>&1)"
    status=$?
    if (( status == 0 )) && [[ "$out" == *"Connection successful"* ]]; then
        ok "Connected"
        return
    fi
    local msg
    msg="$(clean "$out")"
    [[ -n "$msg" ]] || msg="could not connect to $mac"
    fail "$msg"
}

cmd_bt_disconnect() {
    local mac="${1:-}"
    need_arg "$mac" "device address"
    valid_mac "$mac" || fail "invalid device address"
    local out status
    out="$(timeout 12 bluetoothctl disconnect "$mac" 2>&1)"
    status=$?
    if (( status == 0 )) && [[ "$out" == *"Successful disconnected"* || "$out" == *"Device $mac disconnected"* ]]; then
        ok "Disconnected"
        return
    fi
    local msg
    msg="$(clean "$out")"
    [[ -n "$msg" ]] || msg="could not disconnect $mac"
    fail "$msg"
}

cmd_bt_pair() {
    local mac="${1:-}"
    need_arg "$mac" "device address"
    valid_mac "$mac" || fail "invalid device address"
    local out status
    out="$(timeout 20 bluetoothctl pair "$mac" 2>&1)"
    status=$?
    if (( status == 0 )) && [[ "$out" == *"Pairing successful"* || "$out" == *"AlreadyExists"* ]]; then
        timeout 15 bluetoothctl trust "$mac" >/dev/null 2>&1 || true
        ok "Paired"
        return
    fi
    local msg
    msg="$(clean "$out")"
    [[ -n "$msg" ]] || msg="could not pair with $mac"
    fail "$msg"
}

# --- Audio actions ---

cmd_audio_volume() {
    local v
    v="$(clamp_percent "${1:-}")" || exit 1
    wpctl set-volume @DEFAULT_AUDIO_SINK@ "${v}%" >/dev/null 2>&1 || fail "could not set output volume"
    ok "Volume ${v}%"
}

cmd_audio_mute_toggle() {
    wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle >/dev/null 2>&1 || fail "could not toggle output mute"
    if wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | grep -q '\[MUTED\]'; then
        ok "Output muted"
    else
        ok "Output unmuted"
    fi
}

cmd_mic_volume() {
    local v
    v="$(clamp_percent "${1:-}")" || exit 1
    wpctl set-volume @DEFAULT_AUDIO_SOURCE@ "${v}%" >/dev/null 2>&1 || fail "could not set input volume"
    ok "Microphone ${v}%"
}

cmd_mic_mute_toggle() {
    wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle >/dev/null 2>&1 || fail "could not toggle input mute"
    if wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q '\[MUTED\]'; then
        ok "Microphone muted"
    else
        ok "Microphone unmuted"
    fi
}

cmd_sink_set() {
    local name="${1:-}"
    need_arg "$name" "sink name"
    pactl list short sinks 2>/dev/null | awk '{print $2}' | grep -Fxq -- "$name" || fail "unknown output device"
    pactl set-default-sink "$name" >/dev/null 2>&1 || fail "could not select output device"
    ok "Output device set"
}

cmd_source_set() {
    local name="${1:-}"
    need_arg "$name" "source name"
    pactl list short sources 2>/dev/null | awk '{print $2}' | grep -Fxq -- "$name" || fail "unknown input device"
    pactl set-default-source "$name" >/dev/null 2>&1 || fail "could not select input device"
    ok "Input device set"
}

# --- Brightness / touchpad ---

cmd_brightness() {
    local v
    v="$(clamp_percent "${1:-}")" || exit 1
    (( v < 1 )) && v=1
    brightnessctl set "${v}%" >/dev/null 2>&1 || fail "could not set brightness"
    ok "Brightness ${v}%"
}

cmd_touchpad_toggle() {
    local helper="$scr_dir/touchpad.sh"
    if [[ -x "$helper" ]]; then
        "$helper" >/dev/null 2>&1 || fail "touchpad toggle failed"
        ok "Touchpad toggled"
    else
        local line id enabled
        line="$(xinput list --short 2>/dev/null | grep -i touchpad | head -n1)"
        id="$(grep -oE 'id=[0-9]+' <<<"$line" | cut -d= -f2)"
        [[ -n "$id" ]] || fail "no touchpad device found"
        enabled="$(xinput list-props "$id" 2>/dev/null |
            awk -F: '/Device Enabled/ { gsub(/[[:space:]]/, "", $2); print $2; exit }')"
        if [[ "$enabled" == "1" ]]; then
            xinput disable "$id" || fail "could not disable touchpad"
            ok "Touchpad disabled"
        else
            xinput enable "$id" || fail "could not enable touchpad"
            ok "Touchpad enabled"
        fi
    fi
}

# --- Session ---

cmd_session() {
    local action="${1:-}"
    case "$action" in
    lock)
        if command -v xfce4-screensaver-command >/dev/null 2>&1; then
            timeout 5 xfce4-screensaver-command --lock >/dev/null 2>&1 || fail "could not lock the screen"
        else
            timeout 5 loginctl lock-session >/dev/null 2>&1 || fail "could not lock the screen"
        fi
        ok "Locking"
        ;;
    logout)
        timeout 5 i3-msg exit >/dev/null 2>&1 || fail "could not log out"
        ok "Logging out"
        ;;
    suspend)
        timeout 5 systemctl --no-block suspend >/dev/null 2>&1 || fail "sleep request was denied"
        ok "Suspending"
        ;;
    reboot)
        timeout 5 systemctl --no-block reboot >/dev/null 2>&1 || fail "reboot request was denied"
        ok "Rebooting"
        ;;
    shutdown)
        timeout 5 systemctl --no-block poweroff >/dev/null 2>&1 || fail "shutdown request was denied"
        ok "Shutting down"
        ;;
    *)
        fail "unknown session action: $action"
        ;;
    esac
}

# --- Quick actions ---

launch_detached() {
    setsid "$@" >/dev/null 2>&1 </dev/null &
}

cmd_action() {
    local action="${1:-}"
    case "$action" in
    reload-i3)
        i3-msg reload >/dev/null 2>&1 || fail "i3 reload failed"
        ok "i3 reloaded"
        ;;
    restart-polybar)
        pkill -x polybar >/dev/null 2>&1 || true
        sleep 0.3
        launch_detached polybar main
        ok "Polybar restarted"
        ;;
    restart-picom)
        launch_detached sh -c 'pkill -x picom 2>/dev/null || true; sleep 0.3; exec picom -b'
        ok "Restarting picom"
        ;;
    restart-quickshell)
        launch_detached sh -c 'sleep 0.4; pkill -x quickshell 2>/dev/null || true; sleep 0.8; pkill -9 -x quickshell 2>/dev/null || true; exec env QS_NO_RELOAD_POPUP=1 quickshell -p "$HOME/.config/quickshell/shell.qml"'
        ok "Restarting Quickshell"
        ;;
    reload-wallpaper)
        launch_detached "$scr_dir/wallpaper.sh"
        ok "Wallpaper reloaded"
        ;;
    next-wallpaper)
        launch_detached "$scr_dir/wallpaper.sh" -n
        ok "Next wallpaper"
        ;;
    wallpaper-picker)
        launch_detached "$scr_dir/wallselect.sh"
        ok "Opening wallpaper picker"
        ;;
    polybar-style)
        launch_detached "$scr_dir/polybarstyles.sh"
        ok "Opening polybar style picker"
        ;;
    display-properties)
        launch_detached x11-display-properties
        ok "Opening display options"
        ;;
    *)
        fail "unknown action: $action"
        ;;
    esac
}

focus_state() {
    printf '%s\n' "${XDG_RUNTIME_DIR:-/tmp}/quickshell-controlcenter-focus"
}

# X11 override-redirect popups do not receive input focus from the window
# manager. Focus the visible full-size popup and remember where focus was.
cmd_focus_popup() {
    command -v xdotool >/dev/null 2>&1 || return 0
    local state prev prev_name id name geo WIDTH HEIGHT X Y WINDOW SCREEN target="" best=0 area
    state="$(focus_state)"
    prev="$(xdotool getwindowfocus 2>/dev/null || true)"
    if [[ "$prev" =~ ^[0-9]+$ ]]; then
        prev_name="$(xdotool getwindowname "$prev" 2>/dev/null || true)"
        if [[ "$prev_name" != "quickshell" ]]; then
            printf '%s\n' "$prev" >"$state"
        fi
    fi
    while IFS= read -r id; do
        [[ "$id" =~ ^[0-9]+$ ]] || continue
        name="$(xdotool getwindowname "$id" 2>/dev/null || true)"
        [[ "$name" == "quickshell" ]] || continue
        geo="$(xdotool getwindowgeometry --shell "$id" 2>/dev/null || true)"
        WIDTH=0; HEIGHT=0; X=0; Y=0; WINDOW="$id"; SCREEN=0
        eval "$geo"
        (( WIDTH >= 300 && HEIGHT >= 200 )) || continue
        area=$(( WIDTH * HEIGHT ))
        if (( area > best )); then
            best=$area
            target="$id"
        fi
    done < <(xdotool search --onlyvisible --class '.*' 2>/dev/null || true)
    if [[ -n "$target" ]]; then
        xdotool windowfocus "$target" 2>/dev/null || true
    fi
    ok "Popup focused"
}

cmd_restore_focus() {
    command -v xdotool >/dev/null 2>&1 || return 0
    local state prev id name geo WIDTH=0 HEIGHT=0 X=0 Y=0 WINDOW="" SCREEN=0
    state="$(focus_state)"
    [[ -r "$state" ]] || return 0
    prev="$(cat "$state" 2>/dev/null || true)"
    # If another full-size popup has taken over, leave its focus alone.
    while IFS= read -r id; do
        [[ "$id" =~ ^[0-9]+$ ]] || continue
        name="$(xdotool getwindowname "$id" 2>/dev/null || true)"
        [[ "$name" == "quickshell" ]] || continue
        geo="$(xdotool getwindowgeometry --shell "$id" 2>/dev/null || true)"
        WIDTH=0; HEIGHT=0; X=0; Y=0; WINDOW="$id"; SCREEN=0
        eval "$geo"
        if (( WIDTH >= 300 && HEIGHT >= 200 )); then
            return 0
        fi
    done < <(xdotool search --onlyvisible --class '.*' 2>/dev/null || true)
    rm -f "$state"
    if [[ "$prev" =~ ^[0-9]+$ ]]; then
        xdotool windowfocus "$prev" 2>/dev/null || true
    fi
    ok "Focus restored"
}

# A click outside the focused popup must hand focus to the clicked i3 window.
# Override-redirect popup focus does not go through i3's normal click handler,
# and i3 will not re-send input focus when the clicked container was already
# the focused one, so force X focus back onto the resolved client window too.
cmd_focus_outside() {
    command -v xdotool >/dev/null 2>&1 || return 0
    command -v i3-msg >/dev/null 2>&1 || return 0
    command -v jq >/dev/null 2>&1 || return 0
    local loc win name px py out focus_xid="" visible
    loc="$(xdotool getmouselocation --shell 2>/dev/null || true)"
    win="$(awk -F= '/^WINDOW=/{ print $2; exit }' <<<"$loc")"
    px="$(awk -F= '/^X=/{ print $2; exit }' <<<"$loc")"
    py="$(awk -F= '/^Y=/{ print $2; exit }' <<<"$loc")"
    [[ "$win" =~ ^[0-9]+$ ]] || return 0
    name="$(xdotool getwindowname "$win" 2>/dev/null || true)"
    [[ "$name" == "quickshell" ]] && return 0
    rm -f "$(focus_state)"
    out="$(i3-msg "[id=$win] focus" 2>/dev/null || true)"
    if [[ "$out" == *'"success":true'* ]]; then
        focus_xid="$win"
    fi
    if [[ -z "$focus_xid" && "$px" =~ ^[0-9]+$ && "$py" =~ ^[0-9]+$ ]]; then
        visible="$(i3-msg -t get_workspaces 2>/dev/null | jq -c '[.[] | select(.visible) | .name]' 2>/dev/null || true)"
        if [[ -n "$visible" ]]; then
            focus_xid="$(i3-msg -t get_tree 2>/dev/null | jq -r \
                --argjson px "$px" --argjson py "$py" --argjson visible "$visible" '
                [.. | objects
                 | select(.type == "workspace" and (.name as $n | $visible | index($n)))
                 | .. | objects
                 | select(.window != null)
                 | select(.rect.x <= $px and .rect.y <= $py
                     and (.rect.x + .rect.width) > $px
                     and (.rect.y + .rect.height) > $py)
                 | {window: .window,
                    floating: (.floating == true or .floating == "user_on" or .floating == "auto_on"),
                    area: (.rect.width * .rect.height)}]
                | sort_by([(if .floating then 0 else 1 end), .area])
                | .[0].window // empty' 2>/dev/null | head -1)"
        fi
    fi
    if [[ -z "$focus_xid" ]]; then
        focus_xid="$(i3-msg -t get_tree 2>/dev/null | jq -r '
            .. | objects | select(.focused? == true and (.window // null) != null)
            | .window' 2>/dev/null | head -1)"
    fi
    [[ "$focus_xid" =~ ^[0-9]+$ ]] || return 0
    if [[ "$focus_xid" != "$win" ]]; then
        i3-msg "[id=$focus_xid] focus" >/dev/null 2>&1 || true
    fi
    xdotool windowfocus "$focus_xid" 2>/dev/null || true
    ok "Window focused"
}

cmd_watch_popup() {
    local target="${1:-controlcenter}" method="${2:-close}"
    local px="${3:-0}" py="${4:-0}" pw="${5:-0}" ph="${6:-0}"
    command -v python3 >/dev/null 2>&1 || return 0
    exec python3 - "$target" "$method" "$px" "$py" "$pw" "$ph" <<'PY'
import os
import queue
import subprocess
import sys
import threading

from Xlib import X, XK, display
from Xlib.ext import record
from Xlib.protocol import rq

target, method = sys.argv[1], sys.argv[2]
px, py, pw, ph = (int(value) for value in sys.argv[3:7])
helper = os.path.expanduser("~/.local/share/bin/quickshell-controlcenter.sh")
local = display.Display()
escape = local.keysym_to_keycode(XK.string_to_keysym("Escape"))
actions = queue.Queue()


def run_helper(*args):
    subprocess.run(
        ["bash", helper, *args],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )


# Never run subprocesses or X requests inside the RECORD callback; Xlib's
# record event loop spins if it is re-entered while processing an event.
def worker():
    while True:
        kind, payload = actions.get()
        if kind == "escape":
            subprocess.run(
                ["quickshell", "ipc", "call", target, method],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )
            os._exit(0)
        if kind == "click":
            x, y = payload
            if pw > 0 and ph > 0 and px <= x < px + pw and py <= y < py + ph:
                run_helper("focus-popup")
            else:
                run_helper("focus-outside")


threading.Thread(target=worker, daemon=True).start()
context = local.record_create_context(
    0,
    [record.AllClients],
    [{
        "core_requests": (0, 0),
        "core_replies": (0, 0),
        "ext_requests": (0, 0, 0, 0),
        "ext_replies": (0, 0, 0, 0),
        "delivered_events": (0, 0),
        "device_events": (X.KeyPress, X.ButtonPress),
        "errors": (0, 0),
        "client_started": False,
        "client_died": False,
    }],
)


def on_event(reply):
    if reply.category != record.FromServer or reply.client_swapped:
        return
    data = reply.data
    while data:
        event, data = rq.EventField(None).parse_binary_value(
            data, local.display, None, None)
        if event.type == X.KeyPress and event.detail == escape:
            actions.put(("escape", None))
        elif event.type == X.ButtonPress and event.detail == 1:
            actions.put(("click", (event.root_x, event.root_y)))


local.record_enable_context(context, on_event)
local.record_free_context(context)
PY
}

usage() {
    cat >&2 <<'EOF'
usage: quickshell-controlcenter.sh <command> [args]
  snapshot
  wifi-toggle | wifi-rescan | wifi-connect <ssid> [password] | wifi-disconnect
  bt-toggle | bt-scan | bt-connect <mac> | bt-disconnect <mac> | bt-pair <mac>
  audio-volume <0-100> | audio-mute-toggle | mic-volume <0-100> | mic-mute-toggle
  sink-set <name> | source-set <name>
  brightness <0-100> | touchpad-toggle
  session lock|logout|suspend|reboot|shutdown
  action reload-i3|restart-polybar|reload-wallpaper|next-wallpaper|wallpaper-picker|polybar-style
  focus-popup | focus-outside | restore-focus
  watch-popup <ipc-target> <ipc-method> [x y width height]
EOF
}

command="${1:-}"
[[ $# -gt 0 ]] && shift
case "$command" in
"" | -h | --help) usage; exit 1 ;;
snapshot) cmd_snapshot ;;
wifi-toggle) cmd_wifi_toggle ;;
wifi-rescan) cmd_wifi_rescan ;;
wifi-connect) cmd_wifi_connect "$@" ;;
wifi-disconnect) cmd_wifi_disconnect ;;
bt-toggle) cmd_bt_toggle ;;
bt-scan) cmd_bt_scan ;;
bt-connect) cmd_bt_connect "$@" ;;
bt-disconnect) cmd_bt_disconnect "$@" ;;
bt-pair) cmd_bt_pair "$@" ;;
audio-volume) cmd_audio_volume "${1:-}" ;;
audio-mute-toggle) cmd_audio_mute_toggle ;;
mic-volume) cmd_mic_volume "${1:-}" ;;
mic-mute-toggle) cmd_mic_mute_toggle ;;
sink-set) cmd_sink_set "${1:-}" ;;
source-set) cmd_source_set "${1:-}" ;;
brightness) cmd_brightness "${1:-}" ;;
touchpad-toggle) cmd_touchpad_toggle ;;
session) cmd_session "${1:-}" ;;
action) cmd_action "${1:-}" ;;
focus-popup) cmd_focus_popup ;;
focus-outside) cmd_focus_outside ;;
restore-focus) cmd_restore_focus ;;
watch-popup) cmd_watch_popup "${1:-}" "${2:-}" "${3:-0}" "${4:-0}" "${5:-0}" "${6:-0}" ;;
*) usage; exit 1 ;;
esac
