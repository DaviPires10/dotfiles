#!/usr/bin/env bash

dir="${XDG_CONFIG_HOME:-$HOME/.config}/rofi"
theme="powermenu"

# Info
lastlogin="$(last "$USER" | head -n1 | tr -s ' ' | cut -d' ' -f5,6,7)"
uptime="$(uptime -p | sed 's/up //g')"
host="$(hostnamectl hostname 2>/dev/null || hostname)"

# Rofi runner (script-local bindings only)
run_rofi() {
	cat <<EOF | rofi \
		-dmenu \
		-p " $USER@$host" \
		-mesg "󰍹 Last Login: $lastlogin |  Uptime: $uptime" \
		-theme "${dir}/${theme}.rasi" \
		-kb-select-1 "l" \
		-kb-select-2 "e" \
		-kb-select-3 "s" \
		-kb-select-4 "r" \
		-kb-select-5 "z" \
		-kb-select-6 "h" \
		-selected-row 2

󰍃




EOF
}

# Get selected entry
chosen="$(run_rofi | cut -d'|' -f1)"

# Execute action
case "$chosen" in
	)
		loginctl lock-session
		;;
	󰍃)
		i3-msg exit
		;;
	)
		systemctl poweroff
		;;
	)
		systemctl reboot
		;;
	)
		systemctl suspend
		;;
	)
		systemctl hibernate
		;;
	*)
		exit 0
		;;
esac
