#!/usr/bin/env bash
# Scroll a fullscreen app half a page in small steps, by sending it mouse wheel events.
# Claude Code moves 3 lines per event, if "wheelScrollAccelerationEnabled" is false in
# ~/.claude/settings.json. Otherwise quick events add up to much more than half a page.
# Usage: tmux_smooth_scroll.sh <up|down> <pane id> <pane width> <pane height>
button=64 # wheel up
[ "$1" = down ] && button=65
event=$(printf '\033[<%d;%d;%dM' "$button" "$(($3 / 2))" "$(($4 / 3))")

steps=$(($4 / 6))
for ((i = 0; i < (steps > 0 ? steps : 1); i++)); do
    tmux send-keys -t "$2" -l "$event" || exit 0
    sleep 0.015
done
