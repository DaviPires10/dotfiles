#!/usr/bin/env bash
#
# lowbat – Low battery alert using notify-send

# ---------------------------- Defaults ----------------------------------
DEFAULT_BUTTON_TEXT="Suspend"
DEFAULT_BUTTON_CMDL="systemctl suspend"

LOW_LEVEL=20          # low battery threshold (%)
RISK_LEVEL=10         # critical threshold (%)
BUTTON_TEXT="$DEFAULT_BUTTON_TEXT"
BUTTON_CMD="$DEFAULT_BUTTON_CMDL"
DAEMON=false

# Internal state
ACTIVE_ID=""
ACTION_PID=""
STATE="none"          # "none", "low", "risky", "charging"
LAST_LEVEL=""

# ---------------------------- Helper Functions --------------------------
print_help() {
    printf '\033[1;34mLow battery alert\033[0m\n\n'
    printf '\033[1;34mUsage:\033[0m\n'
    printf '  \033[38;5;14m%s [OPTIONS]\033[0m\n' "$0"
    printf '  \033[38;5;14m%s help\033[0m\n\n' "$0"
    printf '\033[1;34mOptions:\033[0m\n'
    printf '  -D, --daemon            Run as a background, detached process\n'
    printf '  -l, --low <level>       Low battery level (default: 20)\n'
    printf '  -r, --risky <level>     Risky battery level (default: 10)\n'
    printf '  -b, --btn <text>        Secondary button text (default: '\''Suspend'\'')\n'
    printf '  -B, --btn-cmd <cmd>     Secondary button command (default: '\''systemctl suspend'\'')\n'
    printf '  -h, --help              Show this help message and exit\n\n'
    printf '\033[1;34mExamples:\033[0m\n'
    printf '  %s -l 15 -r 5\n' "$0"
    printf '  %s -D -b "Suspend" -B "systemctl suspend"\n' "$0"
    printf '  %s --low 25 --risky 8 --daemon\n' "$0"
}

# Read battery capacity (returns -1 on error)
get_capacity() {
    local cap
    if read -r cap < /sys/class/power_supply/BAT0/capacity 2>/dev/null; then
        printf '%s' "$cap"
    else
        printf '%s' -1
    fi
}

# Read battery status ("Charging", "Discharging", "Full" or "Unknown")
get_status() {
    local status
    if read -r status < /sys/class/power_supply/BAT0/status 2>/dev/null; then
        printf '%s' "$status"
    else
        printf '%s' "Unknown"
    fi
}

cleanup() {
    if [[ -n "${ACTION_PID:-}" ]]; then
        kill "$ACTION_PID" 2>/dev/null || true
    fi
}

# Send (or replace) the battery notification. The notification id returned by
# notify-send is remembered so later updates edit the same on-screen card.
send_notification() {
    local state="$1"
    local percentage="$2"
    local status="$3"
    local urgency summary body hint_state timeout app_name
    local action_label="" action_cmd=""

    case "$state" in
        low)
            urgency="normal"
            summary="Battery low"
            body="${percentage}% remaining"
            hint_state="low"
            timeout=0
            app_name="Low Battery"
            ;;
        risky)
            urgency="critical"
            summary="Battery critical"
            body="${percentage}% remaining"
            hint_state="critical"
            timeout=0
            app_name="Low Battery"
            action_label="$BUTTON_TEXT"
            action_cmd="$BUTTON_CMD"
            ;;
        charging|full)
            urgency="low"
            summary="Charger connected"
            body="${percentage}% · ${status}"
            hint_state="$state"
            timeout=3000
            app_name="Battery"
            ;;
        *)
            return
            ;;
    esac

    if [[ -n "$ACTION_PID" ]]; then
        kill "$ACTION_PID" 2>/dev/null || true
        ACTION_PID=""
    fi

    local cmd=("notify-send" "-p")
    if [[ -n "$ACTIVE_ID" ]]; then
        cmd+=("-r" "$ACTIVE_ID")
    fi
    cmd+=("-e" "-u" "$urgency" "-a" "$app_name" "-t" "$timeout"
        "-h" "string:x-quickshell-battery-state:${hint_state}"
        "-h" "int:x-quickshell-battery-level:${percentage}"
        "-h" "string:x-quickshell-skip-history:1")
    if [[ -n "$action_label" && -n "$action_cmd" ]]; then
        cmd+=("-A" "${action_label}=${action_cmd}")
    fi
    cmd+=("$summary" "$body")

    local id=""
    if [[ -n "$action_label" && -n "$action_cmd" ]]; then
        # notify-send waits for action notifications; read its printed id in
        # the background so battery updates and charger events are not blocked.
        local id_file
        id_file=$(mktemp "${TMPDIR:-/tmp}/lowbat-id.XXXXXX") || id_file=""
        if [[ -z "$id_file" ]]; then
            "${cmd[@]}" >/dev/null 2>&1 &
            ACTION_PID=$!
            return
        fi
        "${cmd[@]}" >"$id_file" 2>/dev/null &
        local worker=$!
        ACTION_PID="$worker"
        for _ in {1..40}; do
            if [[ -s "$id_file" ]]; then
                IFS= read -r id < "$id_file" || true
                [[ -n "$id" ]] && break
            fi
            if ! kill -0 "$worker" 2>/dev/null; then
                if [[ -s "$id_file" ]]; then
                    IFS= read -r id < "$id_file" || true
                fi
                break
            fi
            sleep 0.05
        done
        rm -f "$id_file"
    else
        local output
        output=$("${cmd[@]}" 2>/dev/null) || true
        id="${output%%$'\n'*}"
    fi

    if [[ "$id" =~ ^[0-9]+$ ]]; then
        ACTIVE_ID="$id"
    fi
}

# Main loop: checks battery and shows/hides notifications
main_loop() {
    trap cleanup EXIT
    trap 'exit 0' INT TERM
    local cap status new_state alert_state notify_state
    while true; do
        cap=$(get_capacity)
        status=$(get_status)

        if [[ "$cap" == "-1" ]]; then
            echo "Error: cannot read battery capacity. Exiting." >&2
            exit 1
        fi

        if [[ "$status" == "Charging" || "$status" == "Full" ]]; then
            if [[ "$STATE" == "low" || "$STATE" == "risky" ]]; then
                # An alert is active: turn it into the green connected notice,
                # which the shell dismisses after a short timeout.
                notify_state="charging"
                [[ "$status" == "Full" ]] && notify_state="full"
                send_notification "$notify_state" "$cap" "$status"
                STATE="charging"
                LAST_LEVEL="$cap"
            elif [[ "$STATE" != "charging" ]]; then
                STATE="charging"
                LAST_LEVEL="$cap"
            fi
        else
            alert_state="none"
            if [[ "$cap" -le "$LOW_LEVEL" ]]; then
                if [[ "$cap" -le "$RISK_LEVEL" ]]; then
                    alert_state="risky"
                else
                    alert_state="low"
                fi
            fi

            if [[ "$alert_state" == "none" ]]; then
                STATE="none"
                LAST_LEVEL="$cap"
            elif [[ "$alert_state" == "$STATE" ]]; then
                if [[ "$cap" != "$LAST_LEVEL" ]]; then
                    send_notification "$alert_state" "$cap" "$status"
                    LAST_LEVEL="$cap"
                fi
            else
                send_notification "$alert_state" "$cap" "$status"
                STATE="$alert_state"
                LAST_LEVEL="$cap"
            fi
        fi

        sleep 5
    done
}

# ---------------------------- Parse Arguments ---------------------------
ORIG_ARGS=("$@")

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            print_help
            exit 0
            ;;
        -D|--daemon)
            DAEMON=true
            shift
            ;;
        -l|--low)
            if [[ $# -ge 2 && "$2" =~ ^[0-9]+$ ]]; then
                LOW_LEVEL="$2"
                shift 2
            else
                echo "Error: -l requires a numeric argument" >&2
                exit 1
            fi
            ;;
        -r|--risky)
            if [[ $# -ge 2 && "$2" =~ ^[0-9]+$ ]]; then
                RISK_LEVEL="$2"
                shift 2
            else
                echo "Error: -r requires a numeric argument" >&2
                exit 1
            fi
            ;;
        -b|--btn)
            if [[ $# -ge 2 ]]; then
                BUTTON_TEXT="$2"
                shift 2
            else
                echo "Error: -b requires an argument" >&2
                exit 1
            fi
            ;;
        -B|--btn-cmd)
            if [[ $# -ge 2 ]]; then
                BUTTON_CMD="$2"
                shift 2
            else
                echo "Error: -B requires an argument" >&2
                exit 1
            fi
            ;;
        *)
            echo "Unknown option: $1" >&2
            echo "Try '$0 --help' for more information." >&2
            exit 1
            ;;
    esac
done

# Validate levels
if [[ $RISK_LEVEL -ge $LOW_LEVEL ]]; then
    printf '\033[38;5;11mWarning: Risky level (%s) is higher than low level (%s)\033[0m\n' "$RISK_LEVEL" "$LOW_LEVEL" >&2
fi

# Show configuration
printf '\033[38;5;87mConfiguration\033[0m:\n'
printf '  \033[38;5;229mDaemon\033[0m ➜ \033[38;5;231m%s\033[0m\n' "$DAEMON"
printf '  \033[38;5;229mLow Level\033[0m ➜ \033[38;5;231m%d%%\033[0m\n' "$LOW_LEVEL"
printf '  \033[38;5;229mRisk Level\033[0m ➜ \033[38;5;231m%d%%\033[0m\n' "$RISK_LEVEL"
printf '  \033[38;5;229mButton Text\033[0m ➜ \033[38;5;231m%s\033[0m\n' "$BUTTON_TEXT"
printf '  \033[38;5;229mButton Command\033[0m ➜ \033[38;5;231m%s\033[0m\n' "$BUTTON_CMD"

# ---------------------------- Daemon Mode -------------------------------
if [[ "$DAEMON" == true ]]; then
    (
        if [[ -t 0 ]]; then exec </dev/null; fi
        if [[ -t 1 ]]; then exec >/dev/null; fi
        if [[ -t 2 ]]; then exec 2>/dev/null; fi
        main_loop
    ) &
    exit 0
else
    main_loop
fi
