#!/usr/bin/env bash
# Refresh waybar, rofi, dunst and polybar.

for proc in waybar rofi dunst; do
    pkill -x "$proc" 2>/dev/null || true
done

if [[ -n "${WAYLAND_DISPLAY}" ]]; then
    waybar >/dev/null 2>&1 &
else
    polybar-msg cmd restart >/dev/null 2>&1 || true
fi

exit 0
