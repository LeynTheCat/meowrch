#!/bin/bash

[[ -n "${MEOWRCH_WALLPAPER_THEME:-}" ]] && exit 0

if pgrep -x "waybar" > /dev/null; then
    killall -SIGUSR2 waybar
fi
