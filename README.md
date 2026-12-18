# caelestia-rice

My desktop customizations: CachyOS · Hyprland 0.56 (Lua config) · [Caelestia](https://github.com/caelestia-dots/shell) shell · kitty · fish.

Some of the look is ported from [denonmaryland/omarchy-dotfiles](https://github.com/denonmaryland/omarchy-dotfiles) (MIT). The top bar is inspired by [Axenide/Ax-Shell](https://github.com/Axenide/Ax-Shell).

## AxBar (`.config/quickshell/axbar`)

A Quickshell top bar that runs on top of Caelestia. It only appears on an empty workspace.

| Piece | What it does |
|---|---|
| Grid button / `Super+Tab` | Workspace overview: a 2×5 grid with live window previews. Type to search, drag a window to move it, middle-click to close it |
| Notch / `Super+G` | Black island with three tabs. **Music**: vinyl art, a wavy progress ring, a wavy seek bar and art-tinted colours. **Claude**: live sessions. **Keys**: a searchable cheat sheet |
| Claude Island | Drops from the top edge when a Claude Code session finishes or needs you; click to jump to it |
| Session chips | One chip per open Claude Code session, next to the Claude icon |
| `Super+H` | Re-show the last Claude message |
| `Super+Backspace` | Go back to where you were before jumping to a Claude session |
| `Super+J` | Peek the bar for 8 s |
| Script chips | `.config/axbar/chips.json`: any shell command shown as a chip (RAM and disk by default) |

Claude Code sessions are tracked by `.local/bin/claude-axbar-hook`. To enable it, merge `claude/settings.hooks.json` into `~/.claude/settings.json`. The hook finds the terminal window by walking the process tree, then writes the session state to `~/.cache/axbar/claude-sessions.json`.

Font: [Lexend](https://fonts.google.com/specimen/Lexend). Icons: Material Symbols Rounded.

## Everything else

| Path | What |
|---|---|
| `.config/hypr/` | Hyprland config (Caelestia's layout, Lua) |
| `.config/caelestia/hypr-user.lua` | Binds, rules, monitors, autostart |
| `.config/caelestia/hypr-look.lua` | Glass blur + macOS-style motion |
| `.config/caelestia/hypr-recess.lua` | Recessed / raised window depth that follows the Caelestia scheme |
| `.config/caelestia/shell.json` | Caelestia shell settings |
| `.config/quickshell/pebble/` | Pebble panels: control corner (`Super+O`), Studio (`Super+Shift+O`), Usage limits (`Super+Ctrl+O` or `Super+Alt+O`, per account: cc, ccb, Codex) |
| `.config/quickshell/gshot`, `desktop-media`, `hypr-settings` | Screenshot UI, desktop music card, settings panel |
| `.config/fastfetch/`, `.config/fish/`, `.config/kitty/`, `.config/tmux/`, `starship*.toml` | Terminal setup |
| `.local/bin/` | Helper scripts: `desktop-switch`, `wallpaper-rotate`, `pebble-usage`, `gshot`, … |

## Install

Install Caelestia (shell + dots) first. Then copy the files into `$HOME`, keeping the same paths:

```sh
git clone https://github.com/itsyaba/caelestia-rice
rsync -a --exclude .git --exclude README.md --exclude claude caelestia-rice/ ~/
qs -c axbar -d
```
