# dotfiles

System configuration extracted from `~/.config`, `~/.local/share/bin`, and zsh.

## Layout

- `.config/` — desktop, window manager, terminal, editor, and application configs
- `.local/share/bin/` — optimized HyDE shell scripts
- `.zshrc`, `.zshenv` — zsh configuration

## Restore

```bash
cp -a .config/. ~/.config/
cp -a .local/share/bin/. ~/.local/share/bin/
cp -a .zshrc .zshenv ~/
```

The scripts create the HyDE cache directories on demand; no `~/.config/hyde` is used.

## Exclusions

Heavy application data, browser profiles, game saves, logs, caches, and credential
stores were not collected. Configuration-only files from small apps are included.

HyDE options (`rofiStyle`, `rofiScale`, wallpaper path, wallbash curve, etc.) live at
the top of `.local/share/bin/globalcontrol.sh`. The wallbash templates live beside
the configs they drive: `.config/polybar/polybar.dcol` and `.config/rofi/rofi.dcol`.
