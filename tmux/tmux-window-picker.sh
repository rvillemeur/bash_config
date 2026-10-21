#!/usr/bin/env bash
# Window picker for the popup bound to prefix+w in tmux.conf.
#
# A tmux "mode" command (choose-tree, choose-window) run via a nested `tmux`
# call inside display-popup targets the pane behind the popup, not the popup
# itself: the real window flips into full-screen tree mode and the nested
# client exits immediately, so the popup just flashes shut. select-window is
# a plain one-shot command instead of a mode, so it has no such ambiguity --
# hence this script instead of a one-liner nested tmux mode command.
#
# Needs bash (mapfile, read -n) rather than the /bin/sh the other tmux-*.sh
# helpers use, because it reads single keystrokes for the j/k/arrow menu.

mapfile -t entries < <(tmux list-windows -F '#{window_index}: #{window_name}')
count=${#entries[@]}
[ "$count" -gt 0 ] || exit 0

sel=0

draw() {
    clear
    for i in "${!entries[@]}"; do
        if [ "$i" -eq "$sel" ]; then
            printf '\033[7m> %s\033[0m\n' "${entries[$i]}"
        else
            printf '  %s\n' "${entries[$i]}"
        fi
    done
}

orig_stty=$(stty -g)
cleanup() { stty "$orig_stty"; tput cnorm; }
trap cleanup EXIT
# -icanon: deliver each keystroke to read as typed, instead of the terminal
# line-buffering until Enter -- without it j/k would only register a key
# after the next Enter press.
stty -icanon -echo min 1 time 0
tput civis

while true; do
    draw
    IFS= read -rsn1 key
    case "$key" in
        $'\x1b')
            # Arrow keys send ESC [ A/B; a lone ESC (no further byte in time)
            # is the cancel key.
            read -rsn1 -t 0.01 next || { exit 0; }
            if [ "$next" = '[' ]; then
                read -rsn1 arrow
                case "$arrow" in
                    A) sel=$(( (sel - 1 + count) % count )) ;;
                    B) sel=$(( (sel + 1) % count )) ;;
                esac
            else
                exit 0
            fi
            ;;
        k) sel=$(( (sel - 1 + count) % count )) ;;
        j) sel=$(( (sel + 1) % count )) ;;
        q) exit 0 ;;
        '')
            idx="${entries[$sel]%%:*}"
            tmux select-window -t ":$idx"
            exit 0
            ;;
    esac
done
