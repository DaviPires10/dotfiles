#!/usr/bin/env bash
# Control center backend for the Quickshell X11 shell.
# snapshot prints tab-separated records; every action prints "ok<TAB>message"
# on success or a human message on stderr with a non-zero exit.

set -u

scr_dir="$(dirname "$(realpath "$0")")"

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

# Saved connection profile UUIDs whose wireless SSID matches the argument.
wifi_profile_uuids() {
    local ssid="${1:-}" uuid profile_ssid
    [[ -n "$ssid" ]] || return 0
    while IFS= read -r uuid; do
        [[ -n "$uuid" ]] || continue
        profile_ssid="$(timeout 2 nmcli -g 802-11-wireless.ssid connection show "$uuid" 2>/dev/null | head -n1)"
        [[ "$profile_ssid" == "$ssid" ]] && printf '%s\n' "$uuid"
    done < <(timeout 3 nmcli -t -f UUID,TYPE connection show 2>/dev/null |
        awk -F: '$2 == "802-11-wireless" { print $1 }')
}

emit_brightness_state() {
    local brightness_val=-1 dir current maximum
    for dir in /sys/class/backlight/*; do
        [[ -r "$dir/brightness" && -r "$dir/max_brightness" ]] || continue
        current="$(<"$dir/brightness")" || continue
        maximum="$(<"$dir/max_brightness")" || continue
        if [[ "$current" =~ ^[0-9]+$ && "$maximum" =~ ^[0-9]+$ ]] && (( maximum > 0 )); then
            brightness_val=$(( (current * 100 + maximum / 2) / maximum ))
            (( brightness_val < 0 )) && brightness_val=0
            (( brightness_val > 100 )) && brightness_val=100
            break
        fi
    done
    if (( brightness_val < 0 )) && command -v brightnessctl >/dev/null 2>&1; then
        brightness_val="$(timeout 2 brightnessctl -m 2>/dev/null |
            awk -F, 'NR == 1 { gsub(/%/, "", $4); print $4 }')"
        [[ "$brightness_val" =~ ^[0-9]+$ ]] || brightness_val=-1
    fi
    printf 'brightness\t%s\n' "$brightness_val"
}

emit_airplane_state() {
    local total=0 blocked=0 dir soft
    for dir in /sys/class/rfkill/rfkill*; do
        [[ -r "$dir/soft" ]] || continue
        soft="$(<"$dir/soft")" || continue
        [[ "$soft" =~ ^[0-9]+$ ]] || continue
        total=$((total + 1))
        (( soft == 1 )) && blocked=$((blocked + 1))
    done
    local airplane=0
    (( total > 0 && blocked == total )) && airplane=1
    printf 'airplane\t%s\n' "$airplane"
}

power_profile_active() {
    local raw
    raw="$(timeout 2 busctl --system get-property net.hadess.PowerProfiles \
        /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile 2>/dev/null)"
    if [[ "$raw" =~ s\ \"([^\"]+)\" ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return
    fi
    if command -v powerprofilesctl >/dev/null 2>&1; then
        timeout 2 powerprofilesctl get 2>/dev/null
    fi
}

power_profiles_available() {
    local raw profile out=""
    raw="$(timeout 2 busctl --system get-property net.hadess.PowerProfiles \
        /net/hadess/PowerProfiles net.hadess.PowerProfiles Profiles 2>/dev/null)"
    if [[ -n "$raw" ]]; then
        while IFS= read -r profile; do
            [[ -n "$profile" ]] || continue
            out+="${out:+,}$profile"
        done < <(grep -oE '"Profile" s "[^"]+"' <<<"$raw" |
            sed -E 's/.*s "([^"]+)"/\1/')
    elif command -v powerprofilesctl >/dev/null 2>&1; then
        out="$(timeout 2 powerprofilesctl list 2>/dev/null |
            awk -F: '/^[ *] [a-z-]+:/ { gsub(/[ *]/, "", $1); printf "%s%s", sep, $1; sep="," }')"
    fi
    printf '%s' "$out"
}

emit_power_state() {
    local active available
    active="$(power_profile_active)"
    available="$(power_profiles_available)"
    printf 'power\t%s\t%s\n' "$(clean "$active")" "$(clean "$available")"
}

emit_audio_state() {
    local default_sink default_source sink_vol source_vol
    local vol_sink=0 muted_sink=0 vol_source=0 muted_source=0
    local sink_json sink_desc="" source_desc="" sink_type="speaker" bt_name=""
    local source_json name desc type device_name is_default mac
    local c_sink c_desc c_sink_type c_bt_name
    local c_source c_default_sink c_sink_desc c_default_source c_source_desc

    default_sink="$(pactl get-default-sink 2>/dev/null)"
    default_source="$(pactl get-default-source 2>/dev/null)"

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

    sink_json="$(timeout 3 pactl -f json list sinks 2>/dev/null)"
    if [[ -n "$sink_json" && -n "$default_sink" ]]; then
        sink_desc="$(jq -r --arg n "$default_sink" \
            'first(.[] | select(.name == $n)) // {} | .description // ""' \
            <<<"$sink_json" 2>/dev/null | head -n1)"
        read -r sink_type bt_name < <(jq -r --arg n "$default_sink" '
            first(.[] | select(.name == $n)) // {} as $s
            | ([$s.name, $s.properties["device.api"], $s.properties["device.bus"], $s.properties["device.icon_name"]]
               | map(. // "") | join(" ") | ascii_downcase) as $all
            | (([ $s.ports[]? | select(.name == ($s.active_port // "")) | ((.type // "") + " " + (.description // "")) ] | first // "")
               + " " + ($s.properties["device.form_factor"] // "")) as $port
            | (if ($all | test("bluez|bluez5|bluetooth")) then "bluetooth"
               elif (($port + " " + ($s.name // "")) | ascii_downcase | test("headphone|headset")) then "headphones"
               elif (($port + " " + ($s.name // "")) | ascii_downcase | test("hdmi|displayport")) then "hdmi"
               else "speaker" end) as $kind
            | ([ $s.properties["device.description"], $s.properties["node.description"], $s.description ]
               | map(select(. != null and . != "" and ((ascii_downcase | test("^bluez|^bluez_output|^bluez_sink")) | not)))
               | first // "") as $bt
            | [$kind, $bt] | @tsv
        ' <<<"$sink_json" 2>/dev/null | head -n1)
        [[ -n "$sink_type" ]] || sink_type="speaker"
        if [[ "$sink_type" == "bluetooth" ]]; then
            if [[ -z "$bt_name" || "$bt_name" == "$default_sink" ]]; then
                mac="$(grep -oE '([0-9A-Fa-f]{2}[_:]){5}[0-9A-Fa-f]{2}' <<<"$default_sink" | head -n1 | tr '_' ':')"
                if [[ -n "$mac" ]]; then
                    bt_name="$(timeout 2 bluetoothctl info "$mac" 2>/dev/null |
                        awk -F': ' '/^[[:space:]]*Name:/ { print $2; exit }')"
                fi
            fi
            [[ -n "$bt_name" ]] || bt_name="$sink_desc"
        else
            bt_name=""
        fi
        while IFS=$'\t' read -r name desc type device_name; do
            [[ -n "$name" ]] || continue
            [[ -n "$type" ]] || type="speaker"
            if [[ "$type" == "bluetooth" ]]; then
                if [[ -z "$device_name" || "$device_name" == "$name" ]]; then
                    if [[ "$name" == "$default_sink" ]]; then
                        device_name="$bt_name"
                    else
                        mac="$(grep -oE '([0-9A-Fa-f]{2}[_:]){5}[0-9A-Fa-f]{2}' <<<"$name" | head -n1 | tr '_' ':')"
                        if [[ -n "$mac" ]]; then
                            device_name="$(timeout 2 bluetoothctl info "$mac" 2>/dev/null |
                                awk -F': ' '/^[[:space:]]*Name:/ { print $2; exit }')"
                        fi
                    fi
                fi
                [[ -n "$device_name" ]] || device_name="$desc"
            else
                device_name=""
            fi
            cleanvar c_sink "$name"
            cleanvar c_desc "$desc"
            cleanvar c_sink_type "$type"
            cleanvar c_bt_name "$device_name"
            is_default=0
            [[ "$name" == "$default_sink" ]] && is_default=1
            printf 'sink\t%s\t%s\t%s\t%s\t%s\n' "$c_sink" "$c_desc" "$is_default" "$c_sink_type" "$c_bt_name"
        done < <(jq -r '
            .[] | . as $s
            | ([$s.name, $s.properties["device.api"], $s.properties["device.bus"], $s.properties["device.icon_name"]]
               | map(. // "") | join(" ") | ascii_downcase) as $all
            | (([ $s.ports[]? | select(.name == ($s.active_port // "")) | ((.type // "") + " " + (.description // "")) ] | first // "")
               + " " + ($s.properties["device.form_factor"] // "")) as $port
            | (if ($all | test("bluez|bluez5|bluetooth")) then "bluetooth"
               elif (($port + " " + ($s.name // "")) | ascii_downcase | test("headphone|headset")) then "headphones"
               elif (($port + " " + ($s.name // "")) | ascii_downcase | test("hdmi|displayport")) then "hdmi"
               else "speaker" end) as $kind
            | ([ $s.properties["device.description"], $s.properties["node.description"], $s.description ]
               | map(select(. != null and . != "" and ((ascii_downcase | test("^bluez|^bluez_output|^bluez_sink")) | not)))
               | first // "") as $bt
            | [ $s.name, ($s.description // $s.name), $kind, $bt ] | @tsv
        ' <<<"$sink_json" 2>/dev/null)
    fi

    source_json="$(timeout 3 pactl -f json list sources 2>/dev/null)"
    if [[ -n "$source_json" && -n "$default_source" ]]; then
        source_desc="$(jq -r --arg n "$default_source" \
            'first(.[] | select(.name == $n)) // {} | .description // ""' \
            <<<"$source_json" 2>/dev/null | head -n1)"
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
    cleanvar c_sink_type "$sink_type"
    cleanvar c_bt_name "$bt_name"
    cleanvar c_default_source "$default_source"
    cleanvar c_source_desc "$source_desc"
    printf 'audio\t%s\t%s\t%s\t%s\t%s\t%s\n' "$vol_sink" "$muted_sink" "$c_default_sink" "$c_sink_desc" "$c_sink_type" "$c_bt_name"
    printf 'mic\t%s\t%s\t%s\t%s\n' "$vol_source" "$muted_source" "$c_default_source" "$c_source_desc"
}

# BlueZ Icon is the most specific hint; fall back to the Class of Device
# major/minor bits, then to the advertised name. Mirrors gnome-control-center.
bt_device_kind() {
    local icon="${1,,}" class_hex="${2:-}" name="${3,,}" cod major minor sub
    case "$icon" in
    *video-display*|*television*|*tv*|*display*) printf 'tv'; return ;;
    *input-gaming*|*gamepad*|*joystick*|*controller*) printf 'controller'; return ;;
    *headset*|*headphone*) printf 'headphones'; return ;;
    *speaker*|*audio-card*|*audio-video*|*multimedia-player*|*audio*) printf 'speaker'; return ;;
    *input-mouse*|*mouse*|*pointing*) printf 'mouse'; return ;;
    *input-keyboard*|*keyboard*) printf 'keyboard'; return ;;
    *phone*|*modem*) printf 'phone'; return ;;
    *computer*|*laptop*) printf 'computer'; return ;;
    *watch*) printf 'watch'; return ;;
    *printer*|*scanner*) printf 'printer'; return ;;
    *camera*) printf 'camera'; return ;;
    *tablet*|*pen*) printf 'tablet'; return ;;
    *remote*) printf 'remote'; return ;;
    esac
    if [[ "$class_hex" =~ ^0[xX]([0-9A-Fa-f]+)$ ]]; then
        cod=$(( 16#${BASH_REMATCH[1]} ))
        major=$(( (cod >> 8) & 31 ))
        minor=$(( (cod >> 2) & 63 ))
        case "$major" in
        1)
            case "$minor" in
            6|7) printf 'tablet' ;;
            *) printf 'computer' ;;
            esac
            return ;;
        2) printf 'phone'; return ;;
        3) printf 'network'; return ;;
        4)
            case "$minor" in
            1|2|6) printf 'headphones' ;;
            *) printf 'speaker' ;;
            esac
            return ;;
        5)
            case "$minor" in
            0x10|0x30) printf 'keyboard' ;;
            0x20) printf 'mouse' ;;
            1|2) printf 'controller' ;;
            3) printf 'remote' ;;
            5|7) printf 'tablet' ;;
            *) printf 'unknown' ;;
            esac
            return ;;
        6)
            case "$minor" in
            1) printf 'tv' ;;
            2|3) printf 'camera' ;;
            4) printf 'printer' ;;
            *) printf 'unknown' ;;
            esac
            return ;;
        7) printf 'watch'; return ;;
        8)
            case "$minor" in
            4) printf 'controller' ;;
            *) printf 'unknown' ;;
            esac
            return ;;
        esac
    fi
    case "$name" in
    *" tv"*|tv*|*television*|*"smart tv"*) printf 'tv' ;;
    *controller*|*gamepad*|*dualsense*|*dualshock*|*xbox*|*"switch pro"*) printf 'controller' ;;
    *headphone*|*headset*|*airpods*|*buds*) printf 'headphones' ;;
    *keyboard*) printf 'keyboard' ;;
    *mouse*) printf 'mouse' ;;
    *speaker*|*soundbar*|*echo*|*homepod*) printf 'speaker' ;;
    *phone*|*iphone*|*galaxy*|*pixel*) printf 'phone' ;;
    *watch*) printf 'watch' ;;
    *printer*) printf 'printer' ;;
    *camera*|*webcam*) printf 'camera' ;;
    *tablet*|*ipad*) printf 'tablet' ;;
    *remote*) printf 'remote' ;;
    *laptop*|*desktop*|*thinkpad*|*macbook*) printf 'computer' ;;
    *) printf 'unknown' ;;
    esac
}

cmd_snapshot() {
    local wifi_on=0 wifi_ssid="" wifi_dev="" line inuse ssid signal security
    local bt_power="no" bt_disc="no"
    local c_wifi_ssid c_wifi_dev c_ssid c_security c_name c_key c_desc_txt c_host c_user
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
        local mac name info paired=0 connected=0 info_name info_icon="" info_class="" kind
        read -r _ mac name <<<"$line"
        [[ "$mac" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]] || continue
        info="$(timeout 2 bluetoothctl info "$mac" 2>/dev/null)"
        [[ "$info" =~ Paired:\ yes ]] && paired=1
        [[ "$info" =~ Connected:\ yes ]] && connected=1
        info_name=""
        while IFS= read -r info_line; do
            case "$info_line" in
            [[:space:]]*Name:*)
                [[ -z "$info_name" ]] && info_name="${info_line#*Name:}"
                ;;
            [[:space:]]*Icon:*)
                info_icon="${info_line#*Icon:}"
                ;;
            [[:space:]]*Class:*)
                info_class="${info_line#*Class:}"
                ;;
            esac
        done <<<"$info"
        info_name="${info_name#"${info_name%%[![:space:]]*}"}"
        info_name="${info_name%"${info_name##*[![:space:]]}"}"
        [[ -n "$info_name" ]] && name="$info_name"
        info_icon="${info_icon#"${info_icon%%[![:space:]]*}"}"
        info_icon="${info_icon%"${info_icon##*[![:space:]]}"}"
        info_class="${info_class#"${info_class%%[![:space:]]*}"}"
        info_class="${info_class%% *}"
        kind="$(bt_device_kind "$info_icon" "$info_class" "$name")"
        cleanvar c_bt_name "$name"
        printf 'bt\t%s\t%s\t%s\t%s\t%s\n' "$mac" "$c_bt_name" "$paired" "$connected" "$kind"
    done < <(timeout 3 bluetoothctl devices 2>/dev/null)

    # --- Audio ---
    emit_audio_state

    # --- Brightness ---
    emit_brightness_state

    # --- Airplane mode ---
    emit_airplane_state

    # --- Power profile ---
    emit_power_state

    local host_raw user_raw
    host_raw="$(uname -n 2>/dev/null)"
    user_raw="$(id -un 2>/dev/null)"
    cleanvar c_host "$host_raw"
    cleanvar c_user "$user_raw"
    printf 'host\t%s\t%s\n' "$c_host" "$c_user"
}

cmd_live_snapshot() {
    emit_audio_state
    emit_brightness_state
    emit_power_state
}

cmd_power_profile() {
    local profile="${1:-}"
    case "$profile" in
    performance | balanced | power-saver) ;;
    *) fail "unknown power profile: ${profile:-missing}" ;;
    esac
    if timeout 3 busctl --system set-property net.hadess.PowerProfiles \
        /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile s "$profile" \
        >/dev/null 2>&1; then
        ok "Power profile set"
        return
    fi
    if command -v powerprofilesctl >/dev/null 2>&1 &&
        timeout 3 powerprofilesctl set "$profile" >/dev/null 2>&1; then
        ok "Power profile set"
        return
    fi
    fail "could not set power profile to $profile"
}

cmd_live_watch() {
    command -v python3 >/dev/null 2>&1 || return 1
    exec python3 - <<'PY'
import ctypes
import glob
import json
import os
import queue
import re
import signal
import subprocess
import sys
import threading
import time

pactl_proc = None


def bye(_signum, _frame):
    try:
        if pactl_proc is not None:
            pactl_proc.terminate()
    except Exception:
        pass
    os._exit(0)


signal.signal(signal.SIGTERM, bye)
signal.signal(signal.SIGINT, bye)
ctypes.CDLL(None).prctl(1, signal.SIGTERM)
if os.getppid() == 1:
    os._exit(0)


def emit(*fields):
    text = []
    for field in fields:
        text.append(str(field).replace("\t", " ").replace("\n", " ").replace("\r", " "))
    try:
        sys.stdout.write("\t".join(text) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        os._exit(0)


def run(cmd, timeout=2.0):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout
    except Exception:
        return ""


def channel_volume(volume):
    if not isinstance(volume, dict) or not volume:
        return 0
    first = next(iter(volume.values()))
    try:
        return int(round(first.get("value", 0) * 100 / 65536.0))
    except Exception:
        return 0


def bluetooth_name(sink_name, fallback=""):
    match = re.search(r"([0-9A-Fa-f]{2}(?:[_:][0-9A-Fa-f]{2}){5})", sink_name or "")
    if match:
        mac = match.group(1).replace("_", ":")
        for line in run(["bluetoothctl", "info", mac], timeout=1.5).splitlines():
            stripped = line.strip()
            if stripped.startswith("Name:"):
                value = stripped.split(":", 1)[1].strip()
                if value:
                    return value
    return fallback


def classify_sink(item):
    name = str(item.get("name") or "")
    props = item.get("properties") or {}
    active = item.get("active_port") or ""
    port_text = ""
    for port in item.get("ports") or []:
        if port.get("name") == active:
            port_text = str(port.get("type") or "") + " " + str(port.get("description") or "")
            break
    all_text = " ".join([
        name,
        str(props.get("device.api") or ""),
        str(props.get("device.bus") or ""),
        str(props.get("device.icon_name") or ""),
    ]).lower()
    port_all = (port_text + " " + str(props.get("device.form_factor") or "") + " " + name).lower()
    if any(token in all_text for token in ("bluez", "bluez5", "bluetooth")):
        kind = "bluetooth"
    elif "headphone" in port_all or "headset" in port_all:
        kind = "headphones"
    elif "hdmi" in port_all or "displayport" in port_all:
        kind = "hdmi"
    else:
        kind = "speaker"
    device_name = ""
    for candidate in (props.get("device.description"), props.get("node.description"), item.get("description")):
        text = str(candidate or "").strip()
        if text and not text.lower().startswith(("bluez", "bluez_output", "bluez_sink")):
            device_name = text
            break
    if kind == "bluetooth":
        if not device_name or device_name == name:
            device_name = bluetooth_name(name, device_name)
        if not device_name:
            device_name = str(item.get("description") or "")
    else:
        device_name = ""
    return kind, device_name


def read_audio():
    info = {}
    try:
        raw = run(["pactl", "-f", "json", "info"])
        if raw:
            info = json.loads(raw)
    except Exception:
        info = {}
    default_sink = info.get("default_sink_name", "") or ""
    default_source = info.get("default_source_name", "") or ""
    try:
        sinks = json.loads(run(["pactl", "-f", "json", "list", "sinks"]) or "[]")
    except Exception:
        sinks = []
    try:
        sources = json.loads(run(["pactl", "-f", "json", "list", "sources"]) or "[]")
    except Exception:
        sources = []
    sink = next((item for item in sinks if item.get("name") == default_sink), None) or {}
    source = next((item for item in sources if item.get("name") == default_source), None) or {}
    sink_type, sink_device = classify_sink(sink)
    return (
        channel_volume(sink.get("volume")),
        1 if sink.get("mute") else 0,
        default_sink,
        sink.get("description") or default_sink,
        sink_type,
        sink_device,
        channel_volume(source.get("volume")),
        1 if source.get("mute") else 0,
        default_source,
        source.get("description") or default_source,
    )


def emit_audio(state, last):
    if state == last:
        return last
    (out_vol, out_mute, sink, sink_desc, sink_type, sink_device,
     mic_vol, mic_mute, source, source_desc) = state
    emit("audio", out_vol, out_mute, sink, sink_desc, sink_type, sink_device)
    emit("mic", mic_vol, mic_mute, source, source_desc)
    return state


def find_backlight():
    for base in sorted(glob.glob("/sys/class/backlight/*")):
        path = os.path.join(base, "brightness")
        max_path = os.path.join(base, "max_brightness")
        try:
            with open(path) as handle:
                int(handle.read().strip())
            with open(max_path) as handle:
                if int(handle.read().strip()) > 0:
                    return (path, max_path)
        except Exception:
            continue
    return None


def read_brightness(paths):
    if not paths:
        return None
    try:
        with open(paths[0]) as handle:
            current = int(handle.read().strip())
        with open(paths[1]) as handle:
            maximum = int(handle.read().strip())
        if maximum <= 0:
            return None
        return max(0, min(100, int(round(current * 100.0 / maximum))))
    except Exception:
        return None


bt_adapters = sorted(glob.glob("/sys/class/bluetooth/hci*"))
bt_path = "/org/bluez/" + os.path.basename(bt_adapters[0]) if bt_adapters else ""


def bluez_bool(prop):
    if not bt_path:
        return False
    raw = run(["busctl", "--system", "get-property", "org.bluez", bt_path,
               "org.bluez.Adapter1", prop], timeout=1.0).strip()
    return raw.endswith("true")


def read_radio(prev_wifi_on):
    raw = run(["busctl", "--system", "get-property", "org.freedesktop.NetworkManager",
               "/org/freedesktop/NetworkManager",
               "org.freedesktop.NetworkManager", "WirelessEnabled"], timeout=1.5).strip()
    if raw.endswith("true"):
        wifi_on = 1
    elif raw.endswith("false"):
        wifi_on = 0
    else:
        wifi_on = prev_wifi_on
    dev = ""
    ssid = ""
    status = run(["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"],
                 timeout=1.5)
    for line in status.splitlines():
        parts = line.split(":")
        if len(parts) < 4 or parts[1] != "wifi":
            continue
        dev = parts[0]
        if parts[2].startswith("connected") and parts[3]:
            ssid = parts[3]
        break
    bt_on = 1 if bluez_bool("Powered") else 0
    bt_disc = 1 if bluez_bool("Discovering") else 0
    airplane = 1
    rfkill_seen = 0
    for path in glob.glob("/sys/class/rfkill/rfkill*/soft"):
        try:
            with open(path) as handle:
                soft = int(handle.read().strip())
        except Exception:
            continue
        rfkill_seen += 1
        if soft == 0:
            airplane = 0
            break
    if rfkill_seen == 0:
        airplane = 0
    power_raw = run(["busctl", "--system", "get-property", "net.hadess.PowerProfiles",
                     "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles",
                     "ActiveProfile"], timeout=1.0).strip()
    power = ""
    if power_raw.startswith('s "') and power_raw.endswith('"'):
        power = power_raw[3:-1]
    return (wifi_on, ssid, dev, bt_on, bt_disc, airplane, power)


def audio_reader():
    global pactl_proc
    while True:
        try:
            proc = subprocess.Popen(["pactl", "subscribe"], stdout=subprocess.PIPE,
                                    stderr=subprocess.DEVNULL, text=True)
            pactl_proc = proc
            if proc.stdout is None:
                time.sleep(1.0)
                continue
            for line in proc.stdout:
                if line.startswith("Event") and (
                        "on sink" in line or "on source" in line or "on server" in line):
                    audio_events.put_nowait("audio")
            proc.wait(timeout=1.0)
        except Exception:
            pass
        time.sleep(1.0)


audio_events = queue.Queue()
threading.Thread(target=audio_reader, daemon=True).start()

backlight = find_backlight()
last_audio = emit_audio(read_audio(), None)
last_brightness = read_brightness(backlight)
if last_brightness is not None:
    emit("brightness", last_brightness)

last_radio = None
radio_interval = 0.4
next_radio = time.monotonic()
while True:
    got_audio = False
    while not audio_events.empty():
        try:
            audio_events.get_nowait()
            got_audio = True
        except queue.Empty:
            break
    if got_audio:
        last_audio = emit_audio(read_audio(), last_audio)

    brightness = read_brightness(backlight)
    if brightness is not None and brightness != last_brightness:
        emit("brightness", brightness)
        last_brightness = brightness

    now = time.monotonic()
    if now >= next_radio:
        next_radio = now + radio_interval
        prev_wifi = last_radio[0] if last_radio else 0
        state = read_radio(prev_wifi)
        if state != last_radio:
            if last_radio is None or state[:3] != last_radio[:3]:
                emit("wifi", state[0], state[1], state[2])
            if last_radio is None or state[3:5] != last_radio[3:5]:
                emit("bluetooth", state[3], state[4])
            if last_radio is None or state[5] != last_radio[5]:
                emit("airplane", state[5])
            if last_radio is None or state[6] != last_radio[6]:
                emit("power", state[6])
            last_radio = state

    time.sleep(0.04)
PY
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

cmd_wifi_password() {
    local ssid="${1:-}" password="${2:-}"
    need_arg "$ssid" "network name"
    need_arg "$password" "new password"
    local uuids=() uuid out active_uuid="" status
    while IFS= read -r uuid; do
        [[ -n "$uuid" ]] && uuids+=("$uuid")
    done < <(wifi_profile_uuids "$ssid")
    (( ${#uuids[@]} > 0 )) || fail "no saved network named $ssid"

    local active_uuids
    active_uuids="$(timeout 3 nmcli -t -f UUID connection show --active 2>/dev/null)"
    for uuid in "${uuids[@]}"; do
        out="$(timeout 10 nmcli connection modify "$uuid" wifi-sec.psk "$password" 2>&1)"
        status=$?
        if (( status != 0 )); then
            local msg
            msg="$(clean "$out")"
            [[ -n "$msg" ]] || msg="could not update password for $ssid"
            fail "$msg"
        fi
        if grep -Fxq "$uuid" <<<"$active_uuids"; then
            active_uuid="$uuid"
        fi
    done

    if [[ -n "$active_uuid" ]]; then
        out="$(timeout 30 nmcli --wait 25 connection up "$active_uuid" 2>&1)"
        status=$?
        if (( status != 0 )); then
            local msg
            msg="$(clean "$out")"
            [[ -n "$msg" ]] || msg="could not reconnect to $ssid"
            [[ "$msg" == *"Error:"* ]] || msg="Error: $msg"
            fail "$msg"
        fi
        ok "Password updated and reconnected to $ssid"
    else
        ok "Password updated for $ssid"
    fi
}

cmd_wifi_forget() {
    local ssid="${1:-}"
    need_arg "$ssid" "network name"
    local uuids=() uuid deleted=0 out status
    while IFS= read -r uuid; do
        [[ -n "$uuid" ]] && uuids+=("$uuid")
    done < <(wifi_profile_uuids "$ssid")
    (( ${#uuids[@]} > 0 )) || fail "no saved network named $ssid"

    for uuid in "${uuids[@]}"; do
        out="$(timeout 10 nmcli connection delete "$uuid" 2>&1)"
        status=$?
        if (( status != 0 )); then
            local msg
            msg="$(clean "$out")"
            [[ -n "$msg" ]] || msg="could not forget $ssid"
            fail "$msg"
        fi
        deleted=$((deleted + 1))
    done
    (( deleted > 0 )) && ok "Forgot $ssid"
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

cmd_bt_forget() {
    local mac="${1:-}"
    need_arg "$mac" "device address"
    valid_mac "$mac" || fail "invalid device address"
    timeout 8 bluetoothctl disconnect "$mac" >/dev/null 2>&1 || true
    local out status
    out="$(timeout 10 bluetoothctl remove "$mac" 2>&1)"
    status=$?
    if (( status == 0 )) && [[ "$out" == *removed* || "$out" == *Removed* ]]; then
        ok "Device forgotten"
        return
    fi
    local msg
    msg="$(clean "$out")"
    [[ -n "$msg" ]] || msg="could not forget $mac"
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

# --- Brightness / touchpad / airplane ---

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


cmd_airplane_toggle() {
    command -v rfkill >/dev/null 2>&1 || fail "rfkill is not installed"
    local total=0 blocked=0 soft
    while IFS= read -r soft; do
        [[ -n "$soft" ]] || continue
        total=$((total + 1))
        [[ "$soft" == "blocked" ]] && blocked=$((blocked + 1))
    done < <(rfkill -n -o SOFT 2>/dev/null)
    if (( total > 0 && blocked == total )); then
        rfkill unblock all 2>/dev/null || fail "could not disable airplane mode"
        ok "Airplane mode off"
    else
        rfkill block all 2>/dev/null || fail "could not enable airplane mode"
        ok "Airplane mode on"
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
    hibernate)
        timeout 5 systemctl --no-block hibernate >/dev/null 2>&1 || fail "hibernate request was denied"
        ok "Hibernating"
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
        local qs_bin qs_log
        qs_bin="$(command -v quickshell 2>/dev/null || true)"
        [[ -n "$qs_bin" ]] || fail "quickshell is not installed"
        qs_log="${TMPDIR:-/tmp}/opencode/qs-run.log"
        mkdir -p "$(dirname "$qs_log")" 2>/dev/null || true
        # A child helper dies with the running shell, so the relaunch runs
        # from a detached session that waits for the old process to exit.
        setsid sh -c '
            sleep 0.4
            pkill -x quickshell 2>/dev/null || true
            # Zombies still match pgrep; wait only on live instances.
            for _ in $(seq 1 25); do
                ps -eo comm=,stat= | awk '\''$1 == "quickshell" && $2 !~ /^Z/ { found = 1 } END { exit !found }'\'' || break
                sleep 0.1
            done
            pkill -9 -x quickshell 2>/dev/null || true
            sleep 0.2
            exec env QS_NO_RELOAD_POPUP=1 "$1" -p "$HOME/.config/quickshell/shell.qml"
        ' sh "$qs_bin" >"$qs_log" 2>&1 </dev/null &
        disown 2>/dev/null || true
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
        (( WIDTH >= 300 && HEIGHT >= 80 )) || continue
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
        if (( WIDTH >= 300 && HEIGHT >= 80 )); then
            return 0
        fi
    done < <(xdotool search --onlyvisible --class '.*' 2>/dev/null || true)
    local current current_name
    current="$(xdotool getwindowfocus 2>/dev/null || true)"
    current_name="$(xdotool getwindowname "$current" 2>/dev/null || true)"
    if [[ "$current" =~ ^[0-9]+$ && "$current" != "$prev" \
            && "$current_name" != "quickshell" && "$current_name" != "i3" \
            && -n "$current_name" ]]; then
        rm -f "$state"
        return 0
    fi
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
    local src="$scr_dir/quickshell-watch-popup.c"
    local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
    local bin="$cache_dir/watch-popup" compiler
    if [[ -r "$src" ]]; then
        if [[ ! -x "$bin" || "$src" -nt "$bin" ]]; then
            mkdir -p "$cache_dir" 2>/dev/null || true
            for compiler in clang cc gcc; do
                command -v "$compiler" >/dev/null 2>&1 || continue
                if "$compiler" -O2 -s -fno-ident -fno-asynchronous-unwind-tables \
                        -fno-unwind-tables -ffunction-sections -fdata-sections \
                        -Wl,--gc-sections -o "$bin.tmp.$$" "$src" -lX11 -lXtst \
                        2>/dev/null; then
                    if command -v strip >/dev/null 2>&1; then
                        strip --strip-all "$bin.tmp.$$" 2>/dev/null || true
                    fi
                    if mv -f "$bin.tmp.$$" "$bin"; then
                        break
                    fi
                fi
                rm -f "$bin.tmp.$$" 2>/dev/null || true
            done
        fi
        if [[ -x "$bin" ]]; then
            exec "$bin" "$target" "$method" "$px" "$py" "$pw" "$ph"
        fi
    fi
    command -v python3 >/dev/null 2>&1 || return 0
    exec python3 - "$target" "$method" "$px" "$py" "$pw" "$ph" <<'PY'
import ctypes
import os
import queue
import signal
import subprocess
import sys
import threading

from Xlib import X, XK, display
from Xlib.ext import record
from Xlib.protocol import rq

ctypes.CDLL(None).prctl(1, signal.SIGTERM)
if os.getppid() == 1:
    os._exit(0)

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
  snapshot | live-snapshot | live-watch
  wifi-toggle | wifi-rescan | wifi-connect <ssid> [password] | wifi-disconnect
  wifi-password <ssid> <new-password> | wifi-forget <ssid>
  bt-toggle | bt-scan | bt-connect <mac> | bt-disconnect <mac> | bt-pair <mac> | bt-forget <mac>
  audio-volume <0-100> | audio-mute-toggle | mic-volume <0-100> | mic-mute-toggle
  sink-set <name> | source-set <name>
  brightness <0-100> | touchpad-toggle | airplane-toggle
  power-profile performance|balanced|power-saver
  session lock|logout|suspend|hibernate|reboot|shutdown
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
live-snapshot) cmd_live_snapshot ;;
live-watch) cmd_live_watch ;;
wifi-toggle) cmd_wifi_toggle ;;
wifi-rescan) cmd_wifi_rescan ;;
wifi-connect) cmd_wifi_connect "$@" ;;
wifi-disconnect) cmd_wifi_disconnect ;;
wifi-password) cmd_wifi_password "$@" ;;
wifi-forget) cmd_wifi_forget "$@" ;;
bt-toggle) cmd_bt_toggle ;;
bt-scan) cmd_bt_scan ;;
bt-connect) cmd_bt_connect "$@" ;;
bt-disconnect) cmd_bt_disconnect "$@" ;;
bt-pair) cmd_bt_pair "$@" ;;
bt-forget) cmd_bt_forget "$@" ;;
audio-volume) cmd_audio_volume "${1:-}" ;;
audio-mute-toggle) cmd_audio_mute_toggle ;;
mic-volume) cmd_mic_volume "${1:-}" ;;
mic-mute-toggle) cmd_mic_mute_toggle ;;
sink-set) cmd_sink_set "${1:-}" ;;
source-set) cmd_source_set "${1:-}" ;;
brightness) cmd_brightness "${1:-}" ;;
power-profile) cmd_power_profile "${1:-}" ;;
touchpad-toggle) cmd_touchpad_toggle ;;
airplane-toggle) cmd_airplane_toggle ;;
session) cmd_session "${1:-}" ;;
action) cmd_action "${1:-}" ;;
focus-popup) cmd_focus_popup ;;
focus-outside) cmd_focus_outside ;;
restore-focus) cmd_restore_focus ;;
watch-popup) cmd_watch_popup "${1:-}" "${2:-}" "${3:-0}" "${4:-0}" "${5:-0}" "${6:-0}" ;;
*) usage; exit 1 ;;
esac
