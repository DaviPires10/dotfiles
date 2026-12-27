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

## Arch Linux requirements

On CachyOS, using the official and CachyOS repositories:

```bash
sudo pacman -S --needed base-devel git \
  i3-wm polybar rofi picom kitty quickshell autotiling-rs flameshot \
  xfce4-screensaver mate-polkit polkit cliphist xwallpaper xsettingsd \
  qt6ct udiskie transmission-cli playerctl brightnessctl \
  networkmanager bluez bluez-utils pipewire pipewire-pulse wireplumber libpulse \
  xdotool xorg-xrandr xorg-xkill jq imagemagick ffmpeg ffmpegthumbnailer \
  sqlite bat mpv mpv-mpris unzip curl xclip libnotify xdg-utils \
  python gcc clang binutils \
  zsh oh-my-zsh-git zsh-autosuggestions zsh-syntax-highlighting \
  fzf zoxide eza fd ripgrep calc \
  ttf-firacode-nerd ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji \
  yazi fastfetch gitui glow thunar htop zed zen-browser-bin
```

From the AUR, using `yay`:

```bash
yay -S --needed omikuji-bin
```

Additional packages and notes:

- `zen-browser-bin` and `oh-my-zsh-git` are available from the CachyOS repositories; on vanilla Arch they are AUR packages.
- `clipmenud` is launched as `clipmenud --watch cliphist store`. The `--watch` option comes from an adapted clipmenu build, not upstream `clipmenu-git`. Build and install it from the clipmenu fork in `../clipmenu` with `make && sudo make install`.
- `oh-my-zsh-git` installs to `/usr/share/oh-my-zsh`, which `.zshrc` expects.
- `swww` is only used by the Wayland branch of `wallpaper.sh`; the X11 branch uses `xwallpaper`.
- `gvfs` is needed for the remote mounts defined in `.config/yazi/vfs.toml`.
- Keybinds reference `xcolor`, `coomer`, and `omikuji`; remove or change those binds if the tools are not installed.
- The `DJ-FOX-C` cursor theme is set in `.xprofile` and is not packaged here.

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
