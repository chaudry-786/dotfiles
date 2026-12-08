#!/bin/bash
# alt+t in tmux: a small terminal pane at the bottom of the window, like VS Code's panel.
#   terminal pane focused   -> hide it (the shell keeps running, parked in the "_hidden" session)
#   terminal pane visible   -> focus it
#   terminal pane hidden    -> bring it back underneath and focus it
#   no terminal pane yet    -> open one underneath, in the current pane's directory
# Each window has its own terminal pane, remembered in the window option @term_pane.
# Usage (from .tmux.conf): tmux_toggle_term.sh <window_id> <pane_id> <pane_current_path>

SIZE=30%
STASH=_hidden

win=$1 cur=$2 dir=$3
term=$(tmux show -wqv -t "$win" @term_pane)

# Forget a terminal pane that has since been closed.
if [ -n "$term" ] && ! tmux list-panes -a -F '#{pane_id}' | grep -qx "$term"; then
    term=
    tmux set -wu -t "$win" @term_pane
fi

if [ -n "$term" ] && [ "$term" = "$cur" ]; then
    # Hide. If it's the only pane left, it has become the main pane: just forget it.
    if [ "$(tmux display -p -t "$win" '#{window_panes}')" -le 1 ]; then
        tmux set -wu -t "$win" @term_pane
        exit 0
    fi
    first=
    tmux has -t "=$STASH" 2>/dev/null || first=$(tmux new-session -d -s "$STASH" -P -F '#{window_id}')
    tmux break-pane -d -s "$term" -t "=$STASH:"
    # "if", not "&&": a non-zero exit makes tmux's run-shell open a "returned 1" page
    if [ -n "$first" ]; then tmux kill-window -t "$first"; fi
elif [ -n "$term" ]; then
    if [ "$(tmux display -p -t "$term" '#{window_id}')" = "$win" ]; then
        tmux select-pane -t "$term"
    else
        tmux join-pane -f -v -l "$SIZE" -s "$term" -t "$win"
    fi
else
    term=$(tmux split-window -f -v -l "$SIZE" -c "$dir" -t "$win" -P -F '#{pane_id}')
    tmux set -w -t "$win" @term_pane "$term"
fi
