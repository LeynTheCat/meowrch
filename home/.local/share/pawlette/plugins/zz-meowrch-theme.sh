#!/bin/bash

[[ -n "${MEOWRCH_WALLPAPER_THEME:-}" ]] || exit 0

command -v hyprctl >/dev/null 2>&1 || exit 0
pgrep -x Hyprland >/dev/null 2>&1 || exit 0

primary="${PAWLETTE_COLOR_PRIMARY:-}"
inactive="${PAWLETTE_COLOR_BORDER_INACTIVE:-}"
nogroup="${PAWLETTE_COLOR_BG_ALT:-}"

[[ -n "$primary" && -n "$inactive" ]] || exit 0

dark=$(python3 -c '
import sys
c = sys.argv[1].lstrip("#")
r, g, b = (int(c[i:i+2], 16) for i in (0, 2, 4))
print("%02x%02x%02x" % tuple(int(v * 0.85) for v in (r, g, b)))
' "$primary")

hyprctl eval "hl.config({ [\"general.col.active_border\"] = { colors = { \"0xff${primary#\#}\", \"0xff${dark}\" }, angle = 45 }, [\"general.col.inactive_border\"] = \"0xff${inactive#\#}\", [\"general.col.nogroup_border\"] = \"0xff${nogroup#\#}\" })" >/dev/null 2>&1

if command -v gsettings >/dev/null 2>&1; then
    hash=$(printf '%s' "$primary" | md5sum | cut -c1-6)
    name="Tela-pawlette-${hash}-$(date +%s)"
    icons="$HOME/.local/share/icons"
    src="$icons/Tela-pawlette"
    dst="$icons/$name"

    if [[ -d "$src" ]]; then
        [[ -e "$dst" ]] && rm -rf "$dst"
        mv "$src" "$dst"
        sed -i "s/^Name=.*/Name=$name/" "$dst/index.theme" 2>/dev/null || true

        if command -v gtk-update-icon-cache >/dev/null 2>&1; then
            gtk-update-icon-cache -f "$dst" >/dev/null 2>&1 || true
        fi
    fi

    gsettings set org.gnome.desktop.interface icon-theme "$name" >/dev/null 2>&1

    for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
        [[ -f "$f" ]] && sed -i "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$name/" "$f"
    done

    mapfile -t stale < <(find "$icons" -maxdepth 1 -type d -name 'Tela-pawlette-*' \
        -printf '%T@ %p\n' 2>/dev/null | sort -nr | awk 'NR > 4 {print $2}')

    for stale_dir in "${stale[@]}"; do
        [[ "$stale_dir" == "$dst" ]] || rm -rf "$stale_dir" 2>/dev/null || true
    done
fi
