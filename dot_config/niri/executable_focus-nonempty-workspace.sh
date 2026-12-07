#!/bin/sh
# Keep empty workspaces out of the weekday workday while allowing them otherwise.
set -eu

if [ -z "${NIRI_SOCKET:-}" ]; then
    for socket in "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/niri.wayland-*.sock; do
        if [ -S "$socket" ]; then
            NIRI_SOCKET=$socket
            export NIRI_SOCKET
            break
        fi
    done
fi

# WIB: weekdays 08:00 inclusive through 17:00 exclusive.
now=$(TZ=Asia/Jakarta date '+%u%H%M')
day=${now%????}
time=${now#?}
workday=false
if [ "$day" -ge 1 ] && [ "$day" -le 5 ] && [ "$time" -ge 0800 ] && [ "$time" -lt 1700 ]; then
    workday=true
fi

workspaces=$(niri msg -j workspaces) || exit 1

case "${1:?usage: focus-nonempty-workspace.sh up|down|index N}" in
    up|down)
        direction=$1
        if [ "$direction" = up ]; then delta=-1; else delta=1; fi
        focused=$(printf '%s' "$workspaces" | jq -er '.[] | select(.is_focused == true)') || exit 0
        output=$(printf '%s' "$focused" | jq -r '.output')
        idx=$(printf '%s' "$focused" | jq -r '.idx')
        target_idx=$((idx + delta))
        target=$(printf '%s' "$workspaces" | jq -er \
            --arg output "$output" --argjson idx "$target_idx" \
            '.[] | select(.output == $output and .idx == $idx)') || exit 0
        if [ "$workday" = true ] && [ "$(printf '%s' "$target" | jq -r '.active_window_id != null')" != true ]; then
            exit 0
        fi
        niri msg action focus-workspace "$target_idx"
        ;;
    index)
        target_idx=${2:?usage: focus-nonempty-workspace.sh index N}
        case "$target_idx" in *[!0-9]*|'') echo "invalid workspace index: $target_idx" >&2; exit 2 ;; esac
        if [ "$workday" = true ]; then
            focused=$(printf '%s' "$workspaces" | jq -er '.[] | select(.is_focused == true)') || exit 0
            output=$(printf '%s' "$focused" | jq -r '.output')
            target=$(printf '%s' "$workspaces" | jq -er \
                --arg output "$output" --argjson idx "$target_idx" \
                '.[] | select(.output == $output and .idx == $idx and .active_window_id != null)') || exit 0
        fi
        niri msg action focus-workspace "$target_idx"
        ;;
    *) echo "invalid mode: $1" >&2; exit 2 ;;
esac
