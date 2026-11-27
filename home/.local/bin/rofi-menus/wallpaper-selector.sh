#!/usr/bin/env bash

# ┏━━━┳━━┳━┓┏━┳━━━┳┓╋╋┏━━┳━┓┏━┓
# ┗┓┏┓┣┫┣┫┃┗┛┃┃┏━━┫┃╋╋┗┫┣┻┓┗┛┏┛
# ╋┃┃┃┃┃┃┃┏┓┏┓┃┗━━┫┃╋╋╋┃┃╋┗┓┏┛
# ╋┃┃┃┃┃┃┃┃┃┃┃┃┏━━┫┃╋┏┓┃┃╋┏┛┗┓
# ┏┛┗┛┣┫┣┫┃┃┃┃┃┃╋╋┃┗━┛┣┫┣┳┛┏┓┗┓
# ┗━━━┻━━┻┛┗┛┗┻┛╋╋┗━━━┻━━┻━┛┗━┛
# The program was created by DIMFLIX
# Github: https://github.com/DIMFLIX

# Configuration
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
WALLPAPERS_DIRS=(
    "${DATA_HOME}/wallpapers"
)
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/mewline/thumbs"
RANDOM_ICON="${DATA_HOME}/meowrch/assets/random.png"
ROFI_THEME="$HOME/.config/rofi/selecting.rasi"
CACHE_MAPPING="$CACHE_DIR/cache_mapping.json"
LOCK_FILE="$CACHE_DIR/cache.lock"
MAX_THREADS=$(nproc 2>/dev/null || echo 4)
RADIUS=15

NEOWALL_SHADERS_DIR="${DATA_HOME}/wallpapers/neowall"
NEOWALL_DEFAULT_SHADER="$NEOWALL_SHADERS_DIR/cosmic_nebula.glsl"
STOCK_SHADER_DIRS=(
    /usr/share/neowall/shaders
    "${DATA_HOME}/neowall/shaders"
    "${XDG_CONFIG_HOME:-$HOME/.config}/neowall/shaders"
    "${XDG_CACHE_HOME:-$HOME/.cache}/neowall-theme-sync/shaders"
)
declare -a NEOWALL_SHADERS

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

collect_shaders() {
    NEOWALL_SHADERS=()
    [[ -d "$NEOWALL_SHADERS_DIR" ]] || return 0

    local shader
    while IFS= read -r -d '' shader; do
        is_stock_shader "$shader" && continue
        NEOWALL_SHADERS+=("$shader")
    done < <(find "$NEOWALL_SHADERS_DIR" -maxdepth 1 -type f -name '*.glsl' -print0 2>/dev/null)
}


render_neowall_previews() {
    command -v neowall >/dev/null 2>&1 || return 0
    collect_shaders
    ((${#NEOWALL_SHADERS[@]})) || return 0

    local shader name source preview tmp rendered=0
    for shader in "${NEOWALL_SHADERS[@]}"; do
        name=$(basename "$shader" .glsl)
        preview="$NEOWALL_SHADERS_DIR/$name.png"
        [[ -s "$preview" && ! "$shader" -nt "$preview" ]] && continue

        source="$shader"
        [[ -f "$NEOWALL_SHADERS_DIR/$name.neowall" ]] && source="$NEOWALL_SHADERS_DIR/$name.neowall"

        tmp="$preview.tmp.$$"
        if neowall render "$source" -o "$tmp" >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            mv -f "$tmp" "$preview"
            rendered=$((rendered+1))
        else
            rm -f "$tmp"
        fi
    done

    if (( rendered > 0 )); then
        notify-send -a "Wallpaper Selector" \
            "🎨 Pre-rendered $rendered NeoWall shader preview(s)" >/dev/null 2>&1 || true
    fi
}

# Initialize cache directory
mkdir -p "$CACHE_DIR"
touch "$CACHE_MAPPING"

# Locking functions
lock() {
    exec 9>"$LOCK_FILE" || exit 1
    flock -w 30 9 || { 
        echo "Failed to acquire lock"
        rm -f "$LOCK_FILE"
        exit 1
    }
}

unlock() {
    [[ -e /proc/self/fd/9 ]] && flock -u 9
    exec 9>&-
    rm -f "$LOCK_FILE"
}

# Hash generation
get_hash() {
    realpath "$1" | tr -d '\n' | md5sum | awk '{print $1}'
}

# JSON handling
safe_jq() {
    local operation="$1"
    local tmp_file="${CACHE_MAPPING}.tmp"
    
    lock
    if [[ ! -s "$CACHE_MAPPING" ]]; then
        echo '{}' > "$CACHE_MAPPING"
    fi

    if ! jq empty "$CACHE_MAPPING" >/dev/null 2>&1; then
        echo "{}" > "$CACHE_MAPPING"
    fi

    case "$operation" in
        "add")
            local h="$2"
            local p="$3"
            jq --arg h "$h" --arg p "$p" '. + {($h + ".png"): $p}' "$CACHE_MAPPING" > "$tmp_file"
            ;;
        "clean")
            local hashes_json="["
            for h in "${!existing_hashes[@]}"; do
                hashes_json+="\"$h\","
            done
            hashes_json="${hashes_json%,}]"
            
            jq --argjson hashes "$hashes_json" '
                with_entries(select(
                    (.value != "") and (.key as $k | $hashes | index($k) != null)
                ))' "$CACHE_MAPPING" > "$tmp_file"
            ;;
        *)
            echo "Invalid operation" >&2
            return 1
            ;;
    esac

    if jq -e . "$tmp_file" >/dev/null 2>&1; then
        mv "$tmp_file" "$CACHE_MAPPING"
    else
        echo "Invalid JSON generated, aborting update" >&2
        rm -f "$tmp_file"
    fi
    unlock
}

# Cache validation
validate_cache() {
    declare -A existing_hashes
    while IFS= read -r -d $'\0' f; do
        case "$f" in
            "$NEOWALL_SHADERS_DIR"/*.png) is_stock_shader "${f%.png}.glsl" && continue ;;
        esac
        h=$(get_hash "$f")
        existing_hashes["${h}.png"]=1
    done < <(find -L "${WALLPAPERS_DIRS[@]}" -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) -print0 2>/dev/null)

    safe_jq "clean"
    
    while IFS= read -r -d $'\0' thumb; do
        h=$(basename "$thumb")
        if [[ ! ${existing_hashes["$h"]} ]]; then
            rm -f "$thumb"
        fi
    done < <(find "$CACHE_DIR" -name "*.png" -print0)
}

# Thumbnail generation
generate_rounded_thumbnail() {
    local input="$1"
    local output="$2"
    
    magick convert "$input" \
        -resize "500x500^" \
        -gravity center \
        -extent 500x500 \
        -format "png" \
        \( +clone -alpha extract \
            \( -size 500x500 xc:black \
                -draw "fill white roundrectangle 0,0 500,500 $RADIUS,$RADIUS" \
            \) -compose multiply -composite \
        \) -alpha off -compose copyopacity -composite \
        "$output"
}

generate_thumbnails() {
    render_neowall_previews
    validate_cache

    declare -A file_hashes
    declare -a files
    while IFS= read -r -d $'\0' f; do
        [[ -z "$f" || ! -e "$f" ]] && continue
        case "$f" in
            "$NEOWALL_SHADERS_DIR"/*.png) is_stock_shader "${f%.png}.glsl" && continue ;;
        esac
        h=$(get_hash "$f")
        if [[ ! -v file_hashes[$h] ]]; then
            file_hashes[$h]=1
            thumb="$CACHE_DIR/$h.png"
            [[ ! -f "$thumb" || "$f" -nt "$thumb" ]] && files+=("$f")
        fi
    done < <(find -L "${WALLPAPERS_DIRS[@]}" -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) -print0 2>/dev/null)

    ((${#files[@]})) && notify-send -a "Wallpaper Selector" "⏳ Generating ${#files[@]} previews..."
    
    tmp_json_dir=$(mktemp -d -p "$CACHE_DIR" thumbs_json.XXXXXX)
    trap 'rm -rf "$tmp_json_dir"' EXIT

    export -f generate_rounded_thumbnail get_hash
    export CACHE_DIR tmp_json_dir

    printf "%s\0" "${files[@]}" | xargs -0 -P "$MAX_THREADS" -I{} bash -c '
        f="$1"
        [[ -z "$f" || ! -f "$f" ]] && exit 0
        
        h=$(get_hash "$f")
        thumb="$CACHE_DIR/$h.png"
        path=$(realpath -- "$f") || exit 0
        
        if ! generate_rounded_thumbnail "$f" "$thumb" 2>/dev/null; then
            magick convert "$f" -resize "500x500^" -gravity center -extent 500x500 "$thumb" 2>/dev/null || {
                echo "Skipping invalid file: $f" >&2
                exit 0
            }
        fi

        jq -n --arg h "$h.png" --arg p "$path" \
            '"'"'if ($p == "" or $h == "") then empty else {($h): $p} end'"'"' \
            > "$tmp_json_dir/${h}.json.tmp" && mv "$tmp_json_dir/${h}.json.tmp" "$tmp_json_dir/${h}.json"
    ' _ {}

    lock
    {
        [[ ! -f "$CACHE_MAPPING" ]] && echo "{}" > "$CACHE_MAPPING"
        
        tmp_file=$(mktemp -p "$CACHE_DIR" cache_mapping.XXXXXX)
        
        if [[ $(find "$tmp_json_dir" -name "*.json" -print0 | xargs -0 -r jq -e . 2>/dev/null | wc -l) -gt 0 ]]; then
            jq -n 'reduce (inputs | select(. != null)) as $i ({}; . * $i)' "$tmp_json_dir"/*.json > "$tmp_file"
            
            jq -s '.[0] as $orig | .[1] as $new | $orig * $new' "$CACHE_MAPPING" "$tmp_file" > "$tmp_file.merged"
            mv "$tmp_file.merged" "$CACHE_MAPPING"
        fi
        
        rm -f "$tmp_file"
    } 2>/dev/null
    unlock

    rm -rf "$tmp_json_dir"
}

# Rofi integration
generate_rofi_list() {
    echo -en "Random Wallpaper\x00icon\x1f$RANDOM_ICON\n"
    jq -r 'to_entries[] | "\(.value)=\(.key)"' "$CACHE_MAPPING" | while IFS='=' read -r p h; do
        case "$p" in
            "$NEOWALL_SHADERS_DIR"/*.png) continue ;;
        esac
        [[ -f "$CACHE_DIR/$h" ]] && echo -en "$(basename "$p")\x00icon\x1f$CACHE_DIR/$h\n"
    done

    collect_shaders
    for path in "${NEOWALL_SHADERS[@]}"; do
        label=$(basename "$path")
        icon=""
        preview="$NEOWALL_SHADERS_DIR/${label%.*}.png"

        if [[ -s "$preview" ]]; then
            h=$(get_hash "$preview").png
            [[ -f "$CACHE_DIR/$h" ]] && icon="$CACHE_DIR/$h"
        fi

        if [[ -n "$icon" ]]; then
            echo -en "$label\x00icon\x1f$icon\n"
        else
            echo -en "$label\n"
        fi
    done
}

# Main logic
main() {
    command -v magick >/dev/null || { echo "Install imagemagick"; exit 1; }
    command -v jq >/dev/null || { echo "Install jq"; exit 1; }
    command -v rofi >/dev/null || { echo "Install rofi"; exit 1; }

    generate_thumbnails

    if [[ "$1" == "--random" ]]; then
        readarray -t walls < <(jq -r --arg d "$NEOWALL_SHADERS_DIR" '
            .[] | select(startswith($d + "/") | not)' "$CACHE_MAPPING")
        if (( ${#walls[@]} == 0 )); then
            echo "No wallpapers found in cache!"
            exit 1
        fi
        wall="${walls[RANDOM % ${#walls[@]}]}"
    else
        selected=$(generate_rofi_list | rofi -dmenu -i -p "Wallpaper" -theme "$ROFI_THEME")
        [[ -z "$selected" ]] && exit 0

        if [[ "$selected" == "Random Wallpaper" ]]; then
            readarray -t walls < <(jq -r --arg d "$NEOWALL_SHADERS_DIR" '
            .[] | select(startswith($d + "/") | not)' "$CACHE_MAPPING")
            wall="${walls[RANDOM % ${#walls[@]}]}"
        elif [[ "$selected" == *.glsl || "$selected" == *.neowall ]] &&
             [[ -f "$NEOWALL_SHADERS_DIR/$selected" ]]; then
            wall="$NEOWALL_SHADERS_DIR/$selected"
        else
            wall=$(jq -r --arg n "$selected" '
                        to_entries[] | 
                        .value as $path | 
                        ($path | split("/")[-1]) as $fname | 
                        select($fname == $n) | 
                        $path' "$CACHE_MAPPING" | head -n1)
        fi
    fi

    if [[ -f "$wall" ]]; then
        sh "${XDG_BIN_HOME:-$HOME/bin}/set-wallpaper.sh" "$wall"
    fi
}

trap 'unlock; exit' INT TERM EXIT
main "$@"
