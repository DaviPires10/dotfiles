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
NOTIFICATION_ID=9999
STATE="none"          # "none", "low", "risky"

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

# Send a notification with appropriate urgency and action
send_notification() {
    local urgency="$1"          # "low", "normal", "critical"
    local action_label="$2"     # label for the action button, empty if none
    local action_cmd="$3"       # command to run on action, empty if none
    local percentage="$4"
    local summary="Battery is running low"
    local body="Current battery level: ${percentage}%"

    local cmd=("notify-send" "-r" "$NOTIFICATION_ID" "-u" "$urgency" "-a" "Low Battery" "-t" "0")

    if [[ -n "$action_label" && -n "$action_cmd" ]]; then
        cmd+=("-A" "${action_label}=${action_cmd}")
    fi

    cmd+=("$summary" "$body")
    "${cmd[@]}"
}

# Main loop: checks battery and shows/hides notifications
main_loop() {
    local cap status new_state
    while true; do
        cap=$(get_capacity)
        status=$(get_status)

        if [[ "$cap" == "-1" ]]; then
            echo "Error: cannot read battery capacity. Exiting." >&2
            exit 1
        fi

        new_state="none"
        if [[ "$cap" -le "$LOW_LEVEL" && "$status" != "Charging" ]]; then
            if [[ "$cap" -le "$RISK_LEVEL" ]]; then
                new_state="risky"
            else
                new_state="low"
            fi
        fi

        if [[ "$new_state" != "$STATE" ]]; then
            case "$new_state" in
                none)
                    STATE="none"
                    ;;
                low)
                    send_notification "normal" "" "" "$cap"
                    STATE="low"
                    ;;
                risky)
                    send_notification "critical" "$BUTTON_TEXT" "$BUTTON_CMD" "$cap"
                    STATE="risky"
                    ;;
            esac
        fi

        sleep 30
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
