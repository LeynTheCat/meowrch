#!/usr/bin/env python3

import glob
import os
import re
import shutil
import subprocess
from pathlib import Path

if not os.environ.get("MEOWRCH_WALLPAPER_THEME"):
    raise SystemExit(0)

HEX = re.compile(r"#[0-9a-fA-F]{6}\b")
PRIMARY = os.environ.get("PAWLETTE_COLOR_PRIMARY", "").strip().lower()
if not PRIMARY.startswith("#"):
    raise SystemExit(0)

icons = Path(os.path.expanduser("~/.local/share/icons"))
base = icons / "Tela-pawlette"
name = base.name if base.is_dir() else None

if not name:
    try:
        name = subprocess.check_output(
            ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"],
            text=True,
        ).strip().strip("'")
    except (OSError, subprocess.SubprocessError):
        matches = sorted(glob.glob(str(icons / "Tela-pawlette-*")))
        if not matches:
            raise SystemExit(0)
        name = Path(matches[-1]).name

theme = icons / name
if not name.startswith("Tela-pawlette") or not theme.is_dir():
    raise SystemExit(0)

source_dir = Path("/usr/share/icons/Tela-circle-dracula/scalable/mimetypes")
if not source_dir.is_dir():
    raise SystemExit(0)


def neutral(color):
    r, g, b = (int(color[i:i + 2], 16) for i in (1, 3, 5))
    return max(r, g, b) - min(r, g, b) < 28 or max(r, g, b) < 70


target_dir = theme / "scalable" / "mimetypes"
target_dir.mkdir(parents=True, exist_ok=True)

for source in sorted(source_dir.glob("video*.svg")):
    actual = source.resolve()
    if not actual.is_file():
        continue

    text = actual.read_text(encoding="utf-8")
    counts = {}

    for color in (c.lower() for c in HEX.findall(text)):
        if not neutral(color):
            counts[color] = counts.get(color, 0) + 1

    if not counts:
        continue

    accent = max(counts, key=counts.get)
    text = re.sub(re.escape(accent), PRIMARY, text, flags=re.IGNORECASE)
    (target_dir / source.name).write_text(text, encoding="utf-8")

index = theme / "index.theme"
if index.is_file():
    text = index.read_text(encoding="utf-8")
    current = set()
    for line in text.splitlines():
        if line.startswith("Directories="):
            current.update(line.split("=", 1)[1].split(","))

    current.add("scalable/mimetypes")
    text = re.sub(r"(?m)^Directories=.*$", "Directories=" + ",".join(sorted(current)), text)

    if "[scalable/mimetypes]" not in text:
        text += (
            "\n[scalable/mimetypes]\n"
            "Context=MimeTypes\n"
            "Size=64\n"
            "MinSize=22\n"
            "MaxSize=512\n"
            "Type=Scalable\n"
        )

    index.write_text(text, encoding="utf-8")

for tool in ("gtk-update-icon-cache", "gtk4-update-icon-cache"):
    exe = shutil.which(tool)
    if exe:
        subprocess.run([exe, "-f", str(theme)], capture_output=True, timeout=20)
