# dotfiles

System configuration extracted from `~/.config`, `~/.local/share/bin`, and shell startup files.

## Layout

- `.config/` — desktop, window manager, terminal, editor, and application configs
- `.local/share/bin/` — shell scripts (wallpaper, dcol palette, rofi menus, polybar styles)
- `.xprofile`, `.zshrc`, `.zshenv` — X11 session and zsh configuration

The screen locker is `xfce4-screensaver`.

## Restore

```bash
cp -a .config/. ~/.config/
cp -a .local/share/bin/. ~/.local/share/bin/
cp -a .xprofile .zshrc .zshenv ~/
```

The scripts create `~/.cache/dcol` and its subdirectories on demand.

## Exclusions

Heavy application data, browser profiles, game saves, logs, caches, and credential
stores were not collected. Configuration-only files from small apps are included.

Script options (`rofiStyle`, `rofiScale`, wallpaper path, dcol curve, etc.) live at
the top of `.local/share/bin/globalcontrol.sh`. The dcol templates live beside
the configs they drive: `.config/polybar/polybar.dcol` and `.config/rofi/rofi.dcol`.

## Background

These dotfiles began as my original Hyprland configs. Once Hyprland moved to Lua, I switched to i3 and adapted many of the scripts to keep the behavior I was used to. Later, I gave AI a chance to recreate the SwayNC panel using Quickshell, then added more useful widgets.

## Inspiration

- [JaKooLit Hyprland-Dots](https://github.com/JaKooLit/Hyprland-Dots)
- [HyDE](https://github.com/HyDE-Project/HyDE)
- [Chris Titus dotfiles](https://github.com/ChrisTitusTech/dwm-titus) and [hyprland-titus](https://github.com/ChrisTitusTech/hyprland-titus)
- [SwayNotificationCenter](https://github.com/ErikReider/SwayNotificationCenter)
