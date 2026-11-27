#!/usr/bin/env bash

set -u

BIN="${XDG_BIN_HOME:-$HOME/.local/bin}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/neowall/config.vibe"
PALETTE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/pawlette/active_palette.json"

command -v jq >/dev/null 2>&1 || exit 0
[[ -f "$CONFIG" ]] && grep -qE '^[[:space:]]*shader[[:space:]]' "$CONFIG" || exit 0

color() {
    local key="$1" value=""
    case "$key" in
        color_bg)        value="${PAWLETTE_COLOR_BG:-}" ;;
        color_text)      value="${PAWLETTE_COLOR_TEXT:-}" ;;
        color_primary)   value="${PAWLETTE_COLOR_PRIMARY:-}" ;;
        color_secondary) value="${PAWLETTE_COLOR_SECONDARY:-}" ;;
        color_cyan)      value="${PAWLETTE_COLOR_CYAN:-}" ;;
    esac
    if [[ -z "$value" && -f "$PALETTE_FILE" ]]; then
        value=$(jq -r --arg k "$key" '.[$k] // empty' "$PALETTE_FILE" 2>/dev/null)
    fi
    printf '%s\n' "$value"
}

bg=$(color color_bg)
fg=$(color color_text)
primary=$(color color_primary)
secondary=$(color color_secondary)
accent=$(color color_cyan)

[[ -n "$bg" ]] || exit 0

python3 "$BIN/neowall-config.py" palette \
    "$bg" "$fg" "$primary" "$secondary" "$accent" >/dev/null 2>&1 || exit 0

if command -v neowall >/dev/null 2>&1 && neowall ping >/dev/null 2>&1; then
    neowall reload >/dev/null 2>&1 || true
fi
