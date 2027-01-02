#!/usr/bin/env bash

# Streaming JSON snapshot for the Quickshell bar experiment.
# Emits one line per second: RAM, CPU percentage, per-core quiet levels, battery.

declare -a prev_total=() prev_idle=() cur_total=() cur_idle=()
core_count=0

read_cpu() {
    local line rest user nice system idle iowait irq softirq steal idx=0
    while IFS= read -r line; do
        [[ "$line" == cpu[0-9]* ]] || continue
        read -r rest user nice system idle iowait irq softirq steal _ <<< "$line"
        cur_total[idx]=$((user + nice + system + idle + iowait + irq + softirq + steal))
        cur_idle[idx]=$idle
        idx=$((idx + 1))
    done < /proc/stat
    core_count=$idx
}

format_ram() {
    local key value total=0 available="" used tenths
    while IFS=': ' read -r key value _; do
        case "$key" in
            MemTotal) total=$value ;;
            MemAvailable) available=$value; break ;;
        esac
    done < /proc/meminfo
    [[ -n "$available" ]] || available=$total
    used=$((total - available))
    if (( used >= 1048576 )); then
        tenths=$(( (used * 10 + 524288) / 1048576 ))
        printf -v ram "%d.%dG" "$((tenths / 10))" "$((tenths % 10))"
    else
        tenths=$(( (used * 10 + 512) / 1024 ))
        printf -v ram "%d.%dM" "$((tenths / 10))" "$((tenths % 10))"
    fi
}

read_cpu
for ((i = 0; i < core_count; i++)); do
    prev_total[i]=${cur_total[i]}
    prev_idle[i]=${cur_idle[i]}
done

RAMP_CAPACITY=("󰂎" "󰁺" "󰁻" "󰁼" "󰁽" "󰁾" "󰁿" "󰂀" "󰂁" "󰂂" "󰁹")

emit() {
    local sum=0 usage total diff_total diff_idle level i cores="" ram
    for ((i = 0; i < core_count; i++)); do
        diff_total=$((cur_total[i] - prev_total[i]))
        diff_idle=$((cur_idle[i] - prev_idle[i]))
        if (( diff_total > 0 )); then
            usage=$((100 * (diff_total - diff_idle) / diff_total))
        else
            usage=0
        fi
        (( usage < 0 )) && usage=0
        (( usage > 100 )) && usage=100
        sum=$((sum + usage))
        level=$((usage * 8 / 100))
        (( level > 7 )) && level=7
        [[ -n "$cores" ]] && cores+=","
        cores+="$level"
        prev_total[i]=${cur_total[i]}
        prev_idle[i]=${cur_idle[i]}
    done
    (( core_count > 0 )) && sum=$((sum / core_count))

    format_ram

    local battery="" bat_dir cap status icon text idx
    for bat_dir in /sys/class/power_supply/BAT*; do
        [[ -d "$bat_dir" ]] && break
        bat_dir=""
    done
    if [[ -n "$bat_dir" ]]; then
        cap=0
        status=Unknown
        [[ -r "$bat_dir/capacity" ]] && read -r cap < "$bat_dir/capacity"
        [[ -r "$bat_dir/status" ]] && read -r status < "$bat_dir/status"
        [[ "$cap" =~ ^[0-9]+$ ]] || cap=0
        if [[ "$status" == "Full" || ( "$status" == "Charging" && cap -ge 97 ) ]]; then
            icon="󰁹"
            text="${cap}%"
        elif [[ "$status" == "Charging" ]]; then
            icon=""
            printf -v text "%3d%%" "$cap"
        else
            idx=$((cap * 10 / 100))
            (( idx > 10 )) && idx=10
            icon="${RAMP_CAPACITY[idx]}"
            text="${cap}%"
        fi
        battery=$(printf ', "battery": {"percentage": %d, "status": "%s", "icon": "%s", "text": "%s"}' \
            "$cap" "$status" "$icon" "$text")
    fi

    printf '{"ram":"%s","cpu":%d,"cores":[%s]%s}\n' "$ram" "$sum" "$cores" "$battery"
}

first=1
while true; do
    if (( first )); then
        sleep 0.2
        first=0
    else
        sleep 1
    fi
    read_cpu
    emit
done
