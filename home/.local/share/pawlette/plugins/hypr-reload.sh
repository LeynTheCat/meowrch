#!/bin/bash

[[ -n "${MEOWRCH_WALLPAPER_THEME:-}" ]] && exit 0

if pgrep -x "Hyprland" > /dev/null; then
    if command -v hyprctl &> /dev/null; then
        hyprctl reload
    fi
fi
