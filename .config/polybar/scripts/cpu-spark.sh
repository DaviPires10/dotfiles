#!/usr/bin/env bash

SPARKS=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)

read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
prev_total=$((user + nice + system + idle + iowait + irq + softirq + steal))
prev_idle=$idle

sleep 0.1

read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
total=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle_now=$idle

diff_total=$((total - prev_total))
diff_idle=$((idle_now - prev_idle))
if (( diff_total > 0 )); then
    usage=$(( 100 * (diff_total - diff_idle) / diff_total ))
else
    usage=0
fi
(( usage < 0 )) && usage=0
(( usage > 100 )) && usage=100

level=$(( usage * 8 / 100 ))
(( level > 7 )) && level=7
bar=${SPARKS[level]}
bars="$bar$bar$bar$bar"

if   (( usage >= 75 )); then color="#FF5555"
elif (( usage >= 50 )); then color="#F1FA8C"
else                         color="#50fa7b"
fi

printf '%%{F%s}%d%% 󰍛 %s%%{F-}\n' "$color" "$usage" "$bars"
