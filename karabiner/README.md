# macOS key mappings

Goal: the Mac keyboard works like a PC keyboard, by **position**. Keys are named by the label printed on them.

## How it's done

- **Karabiner-Elements** does almost everything. Its settings are `karabiner.json` in this folder;
  `~/.config/karabiner` links here, so changes made in the Karabiner window are saved to the dotfiles too.
- **macOS itself** does two things (set by `scripts/installation.sh`, step `base`):
  caps lock → ctrl at login (`~/Library/LaunchAgents/com.dotfiles.capslock-ctrl.plist`), and the menu shortcuts
  that option+↑/↓ use (`defaults read -g NSUserKeyEquivalents`).
- **Keyboard layout:** British – PC (System Settings > Keyboard > Input Sources), set by hand.

## Bottom-left keys

| Position from the left | MacBook label | Keychron K2 label (switch on **Mac**) | Works as |
|---|---|---|---|
| 1 | fn / 🌐 | — | fn (unchanged) |
| 2 | control | Ctrl | **Ctrl** |
| 3 | option | Win | **Super** (Windows key) |
| 4, next to space | command | Alt | **Alt** |
| — | caps lock | Caps Lock | **Ctrl** |

On the Keychron the switch must be on **Mac**: then it sends the same keys as the MacBook, by position.

## What each key does

- **Ctrl:** ctrl+C/V/X/Z/A/S/F/T/W/L/N/O/P/R/B/I, ctrl+Y redo, ctrl+backspace by word, Home/End by line, like on Windows.
  **ctrl+←/→ switches desktop**, like on Ubuntu (macOS's own shortcut, everywhere).
  **In kitty and VS Code ctrl stays Linux ctrl** (tmux, neovim, shell).
- **Super:** alone opens Spotlight · +tab switch apps · +↑ fill screen · +↓ previous size · +ctrl+←/→ switch desktop ·
  +E Finder · +L lock · +shift+S screenshot of an area.
- **Alt:** alt keys in tmux (alt+t, alt+hjkl), neovim and VS Code · +tab switch apps · +F4 quit app.
- **Full screen:** control+option+F in and out (Super+↑/↓ don't work in full screen).
- **MacBook keyboard only:** `` ` ~ `` (next to left shift) gives `\ |`, `§ ±` (top-left) gives `` ` ¬ ``.
- **Mouse:** the Logitech G203 scrolls like on Linux; the trackpad keeps natural scrolling.

## Turning it off

| To | Do |
|---|---|
| Turn all Karabiner mappings off for now | Karabiner icon in the menu bar > **Quit Karabiner-Elements**. Back on: open Karabiner-Elements. Caps lock stays ctrl |
| Turn off one mapping | Karabiner-Elements > Settings > **Complex Modifications** (rules) or **Simple Modifications** (caps lock, option/command swap) or **Devices** (mouse): remove it |
| Remove Karabiner | `brew uninstall --cask karabiner-elements`, then delete the `~/.config/karabiner` link |
| Caps lock back to caps lock | delete `~/Library/LaunchAgents/com.dotfiles.capslock-ctrl.plist`, quit Karabiner (it maps it too), log out |
| Remove the Super+↑/↓ menu shortcuts | `defaults delete -g NSUserKeyEquivalents` |
| Normal Mac keyboard layout | Input Sources: add **British**, remove **British – PC** |

The installer re-applies all of this when it runs (steps `base` and `karabiner`); skip them with `--skip base,karabiner`.
