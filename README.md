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

The scripts create `~/.config/hyde` and the HyDE cache directories on demand.

## Exclusions

Heavy application data, browser profiles, game saves, logs, caches, and credential
stores were not collected. Configuration-only files from small apps are included.
