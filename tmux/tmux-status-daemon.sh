#!/usr/bin/env bash
# Background refresher for the tmux status-line segments.
#
# tmux-claude-status.sh, tmux-battery.sh and tmux-pomodoro.sh used to be
# called straight from status-format/status-right as #(...) jobs. tmux
# re-expands status-format[] on every screen redraw -- not just every
# status-interval -- so a pane streaming output fast (a busy Claude session)
# forced tmux to fork all three scripts on every single redraw. fork() cost
# scales with the parent's memory size, and the tmux server here sits at
# several GB RSS, so that turned into a sustained ~100% CPU server.
#
# Fix: compute the segments once per loop, on our own timer, outside tmux's
# redraw path, and hand the result to tmux as global user options
# (@claude_status, @battery_status, @pomodoro_status). status-format/
# status-right then reference them as #{@name} -- a pure in-memory lookup,
# no fork, however often tmux redraws.
#
# flock keeps this to one instance server-wide: tmux.conf starts it with
# run-shell on every source-file, including every reload.

set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
LOCK="/tmp/tmux-status-daemon.${USER:-$(id -u)}.lock"

exec 9>"$LOCK"
flock -n 9 || exit 0

interval=$(tmux show -g -v status-interval 2>/dev/null)
case $interval in
    '' | *[!0-9]*) interval=15 ;;
esac

while true; do
    tmux set -g @claude_status "$("$SELF_DIR/tmux-claude-status.sh")" 2>/dev/null
    tmux set -g @battery_status "$("$SELF_DIR/tmux-battery.sh")" 2>/dev/null
    tmux set -g @pomodoro_status "$("$SELF_DIR/tmux-pomodoro.sh")" 2>/dev/null
    sleep "$interval"
done
