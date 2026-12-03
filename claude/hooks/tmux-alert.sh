#!/bin/bash
# Blink this Claude session's tmux window in the status bar when Claude needs a
# decision from you (not every time it finishes a reply).
#   tmux-alert.sh on   - hooks where Claude is blocked on you:
#                          Notification (permission prompts; idle "waiting for input" reminders are skipped)
#                          PreToolUse on AskUserQuestion / ExitPlanMode (a question or a plan to approve)
#                        Starts blinking, unless you're already looking at the window.
#   tmux-alert.sh off  - UserPromptSubmit, and PostToolUse on the same tools: stop blinking
# Selecting the window also stops it (a tmux hook this script installs on the fly),
# so nothing Claude-specific has to live in tmux.conf.
# Set TMUX_ALERT_LOG=/some/file to record every hook payload, to check what fires.

input=$(cat)                        # hook JSON on stdin
[ -n "$TMUX_ALERT_LOG" ] && printf '%s %s %s\n' "$(date +%T)" "$1" "$input" >> "$TMUX_ALERT_LOG"
[ -n "$TMUX_PANE" ] || exit 0       # not running inside tmux

if [ "$1" = off ]; then
    tmux set -w -t "$TMUX_PANE" -u window-status-format 2>/dev/null
    exit 0
fi

# Notifications: only permission prompts are decisions; skip idle reminders.
if [ "$(jq -r '.hook_event_name // ""' <<<"$input" 2>/dev/null)" = Notification ]; then
    type=$(jq -r '.notification_type // ""' <<<"$input" 2>/dev/null)
    msg=$(jq -r '.message // ""' <<<"$input" 2>/dev/null)
    [ "$type" = idle_prompt ] && exit 0
    [ -z "$type" ] && grep -qi 'waiting for your input' <<<"$msg" && exit 0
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
