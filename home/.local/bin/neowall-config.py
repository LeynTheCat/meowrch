#!/usr/bin/env python3
"""Edit ~/.config/neowall/config.vibe without touching the rest of the file.

NeoWall rejects a config that mixes shader-only keys with `path` (and the
other way round), so switching modes also has to clean up the other mode's
keys.
"""

import os
import sys
import tempfile

CONFIG = os.environ.get(
    "NEOWALL_CONFIG", os.path.expanduser("~/.config/neowall/config.vibe")
)
DATA_HOME = os.environ.get("XDG_DATA_HOME", os.path.expanduser("~/.local/share"))
SHADER_DIR = os.path.join(DATA_HOME, "wallpapers", "neowall")
DEFAULT_SHADER = os.path.join(SHADER_DIR, "cosmic_nebula.glsl")
STOCK_SHADER_DIRS = (
    "/usr/share/neowall/shaders",
    os.path.join(DATA_HOME, "neowall", "shaders"),
    os.path.expanduser("~/.config/neowall/shaders"),
)

SHADER_ONLY = {
    "shader", "shader_speed", "shader_fps", "vsync", "palette", "channels",
    "pause_on_fullscreen", "pause_coverage_threshold", "show_fps",
}
IMAGE_ONLY = {
    "path", "mode", "duration", "shuffle", "transition", "transition_duration",
}
TERMINAL_KEYS = {
    "terminal", "term_font_size", "term_font", "term_font_bold",
    "term_font_italic", "term_cols", "term_rows", "term_fg", "term_bg",
    "term_cwd", "term_env", "term_shader", "term_bloom", "term_scanline",
    "term_crt", "term_chroma", "term_fade",
}


def read_config():
    try:
        with open(CONFIG, encoding="utf-8") as f:
            return f.readlines()
    except FileNotFoundError:
        return ["default {\n", "}\n"]


def write_config(lines):
    os.makedirs(os.path.dirname(CONFIG), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(CONFIG), prefix=".config.vibe.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.writelines(lines)
        os.replace(tmp, CONFIG)
    except BaseException:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise


def default_block_bounds(lines):
    start = None
    for i, line in enumerate(lines):
        if line.strip().startswith("default") and "{" in line:
            start = i
            break
    if start is None:
        lines.insert(0, "default {\n")
        start = 0
    depth = 0
    for i in range(start, len(lines)):
        depth += lines[i].count("{") - lines[i].count("}")
        if depth == 0 and i > start:
            return start, i
    lines.append("}\n")
    return start, len(lines) - 1


def block_keys(lines):
    start, end = default_block_bounds(lines)
    keys = set()
    for line in lines[start + 1 : end]:
        stripped = line.strip()
        if stripped and not stripped.startswith("#"):
            keys.add(stripped.split(None, 1)[0])
    return keys


def quote(value):
    if any(ch.isspace() for ch in value) or value.startswith("#"):
        return '"' + value.replace('"', '\\"') + '"'
    return value


def portable(path):
    home = os.path.expanduser("~") + os.sep
    return "~/" + path[len(home):] if path.startswith(home) else path


def resolve_shader(value):
    candidate = os.path.expanduser(os.path.expandvars(value))
    candidates = [candidate]
    if not os.path.splitext(candidate)[1]:
        candidates += [candidate + ".glsl", candidate + ".neowall"]
        candidates += [
            os.path.join(SHADER_DIR, candidate + ext) for ext in (".glsl", ".neowall")
        ]

    path = next((os.path.realpath(c) for c in candidates if os.path.isfile(c)), None)
    if path is None:
        base = os.path.basename(candidate)
        for directory in STOCK_SHADER_DIRS:
            if os.path.isfile(os.path.join(directory, base + ".glsl")) or os.path.isfile(
                os.path.join(directory, base + ".neowall")
            ):
                print(f"Ignoring preinstalled NeoWall shader: {value}", file=sys.stderr)
                return portable(DEFAULT_SHADER)
        sys.exit(f"Not a shader file: {value}")

    if path == os.path.realpath(DEFAULT_SHADER):
        return portable(DEFAULT_SHADER)

    base = os.path.splitext(os.path.basename(path))[0]
    for directory in STOCK_SHADER_DIRS:
        for ext in (".glsl", ".neowall"):
            if os.path.isfile(os.path.join(directory, base + ext)):
                print(f"Ignoring preinstalled NeoWall shader: {path}", file=sys.stderr)
                return portable(DEFAULT_SHADER)
    return portable(path)


def set_keys(updates, removals=()):
    """updates: key -> raw value; removals: keys to delete from default {}."""
    lines = read_config()
    start, end = default_block_bounds(lines)
    block = lines[start + 1 : end]

    new_block = []
    inserted = set()
    for line in block:
        stripped = line.strip()
        key = stripped.split(None, 1)[0] if stripped else ""
        if key in removals:
            continue
        if key in updates:
            if key not in inserted:
                indent = line[: len(line) - len(line.lstrip())]
                new_block.append(f"{indent}{key} {updates[key]}\n")
                inserted.add(key)
            continue
        new_block.append(line)

    for key, value in updates.items():
        if key not in inserted:
            new_block.append(f"  {key} {value}\n")

    write_config(lines[: start + 1] + new_block + lines[end:])


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)

    cmd = sys.argv[1]
    if cmd == "wallpaper" and len(sys.argv) == 4:
        kind, value = sys.argv[2], sys.argv[3]
        if kind == "path":
            if not os.path.isfile(os.path.expanduser(value)):
                sys.exit(f"Not a file: {value}")
            value = os.path.realpath(os.path.expanduser(value))
            set_keys(
                {"path": quote(value)},
                removals=SHADER_ONLY | TERMINAL_KEYS | {"shader"},
            )
        elif kind == "shader":
            keys = block_keys(read_config())
            updates = {"shader": quote(resolve_shader(value))}
            for key, default in (("shader_speed", "0.8"), ("shader_fps", "30")):
                if key not in keys:
                    updates[key] = default
            updates["pause_on_fullscreen"] = "true"
            updates["pause_coverage_threshold"] = "1.0"
            set_keys(updates, removals=IMAGE_ONLY | TERMINAL_KEYS)
        else:
            sys.exit(f"Unknown wallpaper kind: {kind}")
    elif cmd == "palette" and len(sys.argv) >= 3:
        keys = block_keys(read_config())
        if "path" in keys or "shader" not in keys:
            set_keys({}, removals={"palette"})
            return
        colors = []
        for c in sys.argv[2:]:
            c = c.strip().strip('"').strip("'")
            if not c.startswith("#"):
                c = "#" + c
            colors.append(c)
        while len(colors) < 2:
            colors.append(colors[0] if colors else "#ffffff")
        set_keys({"palette": quote(" ".join(colors[:5]))})
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
