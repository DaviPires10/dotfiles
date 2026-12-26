#!/usr/bin/env bash
# Refresh waybar, rofi, swaync, dunst and polybar.

for proc in waybar rofi dunst swaync; do
    pkill -x "$proc" 2>/dev/null || true
done

if [[ -n "${WAYLAND_DISPLAY}" ]]; then
    waybar >/dev/null 2>&1 &
    swaync >/dev/null 2>&1 &
else
    polybar-msg cmd restart >/dev/null 2>&1 || true
fi

exit 0
