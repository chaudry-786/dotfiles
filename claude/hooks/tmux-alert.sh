#!/bin/bash
# Blink this Claude session's tmux window in the status bar when Claude needs you.
#   tmux-alert.sh on   - Stop / Notification hook: start blinking, unless you're already looking at it
#   tmux-alert.sh off  - UserPromptSubmit hook: stop blinking
# Selecting the window also stops it (a tmux hook this script installs on the fly),
# so nothing Claude-specific has to live in tmux.conf.

cat >/dev/null                      # hook JSON on stdin, not needed
[ -n "$TMUX_PANE" ] || exit 0       # not running inside tmux

if [ "$1" = off ]; then
    tmux set -w -t "$TMUX_PANE" -u window-status-format 2>/dev/null
    exit 0
fi

# Already looking at this window? Then there's nothing to flag.
watching=$(tmux display -p -t "$TMUX_PANE" '#{&&:#{window_active},#{session_attached}}' 2>/dev/null)
[ "$watching" = 1 ] && exit 0

# Alternate between an orange "needs you" tab and the normal tab every second
# (status-interval is 1). Commas inside #{?...} must be written as "#,".
on='#[bg=colour237#,fg=colour208]#[bg=colour208#,fg=colour235#,bold] #I #W 󰚩 #[bg=colour237#,fg=colour208#,nobold]'
normal=$(tmux show -gv window-status-format | sed 's/,/#,/g')
fmt="#{?#{e|%%:#{T:@claude_sec},2},${on},${normal}}"

tmux set -g @claude_sec '%s' \; \
     set -w -t "$TMUX_PANE" window-status-format "$fmt" \; \
     set-hook -g 'session-window-changed[77]' 'set -w -u window-status-format'
