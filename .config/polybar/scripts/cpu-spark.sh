#!/bin/bash

# Spark blocks (8 levels)
SPARKS=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)

# Read CPU usage
read cpu user nice system idle iowait irq softirq steal guest < /proc/stat

PREV_TOTAL=$((user+nice+system+idle+iowait+irq+softirq+steal))
PREV_IDLE=$idle

sleep 0.1

read cpu user nice system idle iowait irq softirq steal guest < /proc/stat

TOTAL=$((user+nice+system+idle+iowait+irq+softirq+steal))
IDLE=$idle

DIFF_TOTAL=$((TOTAL - PREV_TOTAL))
DIFF_IDLE=$((IDLE - PREV_IDLE))

USAGE=$(( (100 * (DIFF_TOTAL - DIFF_IDLE)) / DIFF_TOTAL ))

# Generate 4 sparkline icons
BARS=""
for i in 0 1 2 3; do
  LEVEL=$(( USAGE * 8 / 100 ))
  (( LEVEL > 7 )) && LEVEL=7
  BARS+="${SPARKS[$LEVEL]}"
done

if (( USAGE >= 75 )); then
  COLOR="#FF5555"
elif (( USAGE >= 50 )); then
  COLOR="#F1FA8C"
else
  COLOR="#50fa7b"
fi

echo "%{F$COLOR}${USAGE}% 󰍛 $BARS%{F-}"
