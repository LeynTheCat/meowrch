#!/usr/bin/env bash

# ┏━━━┳━━┳━┓┏━┳━━━┳┓╋╋┏━━┳━┓┏━┓
# ┗┓┏┓┣┫┣┫┃┗┛┃┃┏━━┫┃╋╋┗┫┣┻┓┗┛┏┛
# ╋┃┃┃┃┃┃┃┏┓┏┓┃┗━━┫┃╋╋╋┃┃╋┗┓┏┛
# ╋┃┃┃┃┃┃┃┃┃┃┃┃┏━━┫┃╋┏┓┃┃╋┏┛┗┓
# ┏┛┗┛┣┫┣┫┃┃┃┃┃┃╋╋┃┗━┛┣┫┣┳┛┏┓┗┓
# ┗━━━┻━━┻┛┗┛┗┻┛╋╋┗━━━┻━━┻━┛┗━┛
# The program was created by DIMFLIX
# Github: https://github.com/DIMFLIX

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
WALLPAPERS_DIR="${DATA_HOME}/wallpapers"
SHADERS_DIR="$WALLPAPERS_DIR/neowall"
NEOWALL_DEFAULT_SHADER="$SHADERS_DIR/cosmic_nebula.glsl"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
CURRENT_WALL_LINK="$WALLPAPERS_DIR/.current.wall"
SESSION_TYPE=${XDG_SESSION_TYPE:-unknown}
# Path to the dynamic theme state file
DYNAMIC_STATE_FILE="$HOME/.local/state/meowrch/dynamic_theme"
NEOWALL_STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/neowall/state"

mkdir -p "$WALLPAPERS_DIR" "$SHADERS_DIR" || {
    echo "Failed to create wallpapers directory: $WALLPAPERS_DIR"
    exit 1
}

update_wallpaper_link() {
    local target_wallpaper
    target_wallpaper=$(realpath "$1") || return 1

    [[ -L "$CURRENT_WALL_LINK" ]] && rm "$CURRENT_WALL_LINK"

    ln -sfn "$target_wallpaper" "$CURRENT_WALL_LINK" || {
        echo "Failed to create symlink"
        return 1
    }
}

pawlette_dynamic_theme_hook() {
    local wallpaper="$1"

    if [[ -f "$DYNAMIC_STATE_FILE" ]]; then
        state=$(cat "$DYNAMIC_STATE_FILE")
        if [[ "$state" == "1" ]]; then
            # If dynamic themes are enabled, -
            # force Pawlette to rebuild itself to match the new wallpaper
            MEOWRCH_WALLPAPER_THEME=1 pawlette apply image "$wallpaper"
        fi
    fi
}

get_refresh_rate() {
    local default_fps=60
    [[ "$SESSION_TYPE" != "wayland" ]] && echo $default_fps && return

    if command -v wlr-randr >/dev/null; then
        wlr-randr --json 2>/dev/null | jq -r '.[].modes[] | select(.current == true) | .refresh | round' | sort -nr | head -1
    else
        echo $default_fps
    fi
}

get_cursor_pos() {
    [[ "$SESSION_TYPE" != "wayland" ]] && echo "0,0" && return

    if command -v hyprctl >/dev/null; then
        hyprctl cursorpos 2>/dev/null | tr -d ' ' | tr '\n' ',' | sed 's/,$//'
    else
        echo "0,0"
    fi
}

STOCK_SHADER_DIRS=(
    /usr/share/neowall/shaders
    "${XDG_DATA_HOME:-$HOME/.local/share}/neowall/shaders"
    "${XDG_CONFIG_HOME:-$HOME/.config}/neowall/shaders"
    "$HOME/.cache/neowall-theme-sync/shaders"
)

is_stock_shader() {
    local candidate="$1" base dir
    [[ -n "$candidate" ]] || return 1
    [[ "$(realpath -m "$candidate")" == "$(realpath -m "$NEOWALL_DEFAULT_SHADER")" ]] && return 1

    base=$(basename "$candidate")
    base="${base%.*}"
    for dir in "${STOCK_SHADER_DIRS[@]}"; do
        [[ -f "$dir/$base.glsl" || -f "$dir/$base.neowall" ]] && return 0
    done
    return 1
}

find_shader() {
    local candidate="$1" base name ext
    [[ -n "$candidate" ]] || return 1

    case "$candidate" in
        *.glsl|*.neowall)
            [[ -f "$candidate" ]] || return 1
            is_stock_shader "$candidate" && return 1
            realpath "$candidate"
            return 0
            ;;
    esac

    case "$candidate" in
        "$SHADERS_DIR"/*.png) ;;
        *) return 1 ;;
    esac

    base=$(basename "$candidate")
    name="${base%.png}"
    for ext in neowall glsl; do
        [[ -f "$SHADERS_DIR/$name.$ext" ]] || continue
        is_stock_shader "$SHADERS_DIR/$name.$ext" && continue
        printf '%s\n' "$SHADERS_DIR/$name.$ext"
        return 0
    done
    return 1
}

shader_preview() {
    local name
    name=$(basename "$1")
    printf '%s\n' "$SHADERS_DIR/${name%.*}.png"
}

ensure_shader_preview() {
    local shader="$1" preview="$2" tmp
    [[ -s "$preview" && ! "$shader" -nt "$preview" ]] && return 0
    command -v neowall >/dev/null 2>&1 || return 1

    tmp="$preview.tmp.$$"
    if neowall render "$shader" -o "$tmp" >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
        mv -f "$tmp" "$preview"
        return 0
    fi
    rm -f "$tmp"
    return 1
}

awww_available() { command -v awww >/dev/null 2>&1; }
neowall_available() { command -v neowall >/dev/null 2>&1; }

awww_running() {
    awww query >/dev/null 2>&1 || pgrep -x awww-daemon >/dev/null 2>&1
}

neowall_running() {
    neowall ping >/dev/null 2>&1
}

stop_awww() {
    awww_available || return 0
    awww_running || return 0
    awww kill >/dev/null 2>&1 || true

    local attempt=0
    while (( attempt < 20 )) && pgrep -x awww-daemon >/dev/null 2>&1; do
        sleep 0.1
        attempt=$((attempt+1))
    done
}

stop_neowall() {
    neowall_available || return 0
    neowall_running || return 0
    neowall kill >/dev/null 2>&1 || true
}

ensure_awww() {
    local attempt=0 started=0
    while [[ $attempt -lt 20 ]]; do
        awww_running && return 0

        if [[ $started -eq 0 ]]; then
            started=1
            echo "awww-daemon not running, starting it..." >&2
            sh "$BIN_DIR/uwsm-launcher.sh" -t service -s s awww-daemon --no-cache >/dev/null 2>&1 &
        fi

        sleep 0.3
        attempt=$((attempt+1))
    done

    echo "ERROR: awww daemon not available after $attempt attempts" >&2
    return 1
}

ensure_neowall() {
    local attempt=0 started=0
    while [[ $attempt -lt 20 ]]; do
        neowall_running && return 0

        if [[ $started -eq 0 ]]; then
            started=1
            echo "neowall daemon not running, starting it..." >&2

            if [[ "$SESSION_TYPE" == "x11" ]]; then
                setsid neowall </dev/null >/dev/null 2>&1 &
            else
                sh "$BIN_DIR/uwsm-launcher.sh" -t service -s s neowall >/dev/null 2>&1 &
            fi
        fi

        sleep 0.3
        attempt=$((attempt+1))
    done

    echo "ERROR: neowall daemon not available after $attempt attempts" >&2
    return 1
}

apply_awww() {
    awww_available || { echo "Install awww for Wayland" >&2; return 1; }
    ensure_awww || return 1

    local refresh_rate=$(get_refresh_rate)
    local cursor_pos=$(get_cursor_pos)

    if awww img "$1" \
        --transition-bezier .43,1.19,1,.4 \
        --transition-type grow \
        --transition-duration 0.4 \
        --transition-fps "$refresh_rate" \
        --invert-y \
        --transition-pos "$cursor_pos"
    then
        update_wallpaper_link "$1"
        pawlette_dynamic_theme_hook "$1"
    fi
}

apply_feh() {
    command -v feh >/dev/null || { echo "Install feh for X11" >&2; return 1; }

    if feh --no-fehbg --bg-fill "$1"; then
        update_wallpaper_link "$1"
        pawlette_dynamic_theme_hook "$1"
    fi
}

apply_shader() {
    local shader="$1" preview
    neowall_available || { echo "Install neowall for shader wallpapers" >&2; return 1; }
    preview=$(shader_preview "$shader")
    ensure_shader_preview "$shader" "$preview" ||
        echo "WARNING: could not pre-render $shader" >&2

    python3 "$BIN_DIR/neowall-config.py" wallpaper shader "$shader" >/dev/null || {
        echo "Failed to configure neowall shader: $shader" >&2
        return 1
    }

    sh "$BIN_DIR/neowall-palette.sh" >/dev/null 2>&1 || true
    ensure_neowall || return 1

    stop_awww
    neowall reload >/dev/null 2>&1 || true

    if [[ -s "$preview" ]]; then
        update_wallpaper_link "$preview" || true
        pawlette_dynamic_theme_hook "$preview"
    else
        update_wallpaper_link "$shader" || true
    fi
}

apply_image() {
    local wallpaper="$1"

    stop_neowall

    case "$SESSION_TYPE" in
        "wayland") apply_awww "$wallpaper" ;;
        "x11")     apply_feh "$wallpaper" ;;
        *)
            echo "Unknown session type: $SESSION_TYPE"
            echo "Trying fallback methods..."
            awww_available && apply_awww "$wallpaper"
            command -v feh >/dev/null && apply_feh "$wallpaper"
            ;;
    esac
}

apply_current_wallpaper() {
    local target_wall="" shader="" cached="" base="" candidate=""

    if [[ -L "$CURRENT_WALL_LINK" ]]; then
        target_wall=$(readlink -f "$CURRENT_WALL_LINK")
        [[ -f "$target_wall" ]] || target_wall=""
    fi

    if [[ -z "$target_wall" && -f "$NEOWALL_STATE_FILE" ]]; then
        cached=$(awk -F= '/^wallpaper=/{print $2; exit}' "$NEOWALL_STATE_FILE" 2>/dev/null)
        if [[ -n "$cached" ]]; then
            base=$(basename "$cached")
            base="${base%.png}"
            for candidate in "$SHADERS_DIR/$base" "$SHADERS_DIR/$base.png" \
                             "$SHADERS_DIR/$base.glsl" "$SHADERS_DIR/$base.neowall"; do
                shader=$(find_shader "$candidate" 2>/dev/null) && break
            done
            [[ -n "$shader" ]] && target_wall="$shader"
        fi
    fi

    if [[ -z "$target_wall" ]]; then
        echo "Current wallpaper link missing or broken. Selecting random..."

        target_wall=$(find "$WALLPAPERS_DIR" -type f \
            \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) \
            2>/dev/null | shuf -n 1)

        if [[ -z "$target_wall" ]]; then
            echo "No wallpapers found in $WALLPAPERS_DIR"
            exit 1
        fi
    fi

    if shader=$(find_shader "$target_wall"); then
        apply_shader "$shader"
    else
        apply_image "$target_wall"
    fi
}

if [[ "$1" == "--current" ]]; then
    apply_current_wallpaper
    exit $?
else
    [[ -z "$1" ]] && { echo "No wallpaper specified"; exit 1; }
    [[ ! -f "$1" ]] && { echo "File not found: $1"; exit 1; }
fi

if shader=$(find_shader "$1"); then
    apply_shader "$shader"
else
    apply_image "$1"
fi
