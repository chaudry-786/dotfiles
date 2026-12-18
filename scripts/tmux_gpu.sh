#!/bin/bash
# GPU usage for the tmux status bar.
# macOS: tmux-cpu only knows NVIDIA tools, so read Apple Silicon's GPU from ioreg.
# Elsewhere: the tmux-cpu plugin's own script.
if [ "$(uname)" = Darwin ]; then
    pct=$(ioreg -r -d 1 -c IOAccelerator | grep -o '"Device Utilization %"=[0-9]*' | head -1 | cut -d= -f2)
    echo "${pct:-0}%"
else
    exec ~/.tmux/plugins/tmux-cpu/scripts/gpu_percentage.sh
fi
