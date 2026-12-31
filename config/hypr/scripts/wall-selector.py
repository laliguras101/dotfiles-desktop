#!/usr/bin/env python3
import sys
import os
import hashlib
import subprocess
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

WALL_DIR = Path.home() / "wallpapers"
THUMB_DIR = Path.home() / ".cache" / "wallpaper-thumbnails"
SWWW_SCRIPT = Path.home() / ".config" / "hypr" / "scripts" / "swww-all.sh"
ROFI_THEME = Path.home() / ".config" / "rofi" / "wallpaper-gallery.rasi"

if not WALL_DIR.exists():
    subprocess.run(["notify-send", "Error", "Wallpaper directory not found"])
    sys.exit(1)

THUMB_DIR.mkdir(parents=True, exist_ok=True)

# Optional theme filter argument
target_dir = WALL_DIR
if len(sys.argv) > 1 and sys.argv[1]:
    sub = WALL_DIR / sys.argv[1].lower()
    if sub.is_dir():
        target_dir = sub

extensions = {".jpg", ".jpeg", ".png", ".webp"}
images = []
for root, _, files in os.walk(target_dir):
    for f in sorted(files):
        p = Path(root) / f
        if p.suffix.lower() in extensions:
            images.append(p)

if not images:
    subprocess.run(["notify-send", "Wallpaper Selector", "No wallpapers found"])
    sys.exit(0)

def ensure_thumbnail(img_path):
    h = hashlib.md5(str(img_path.resolve()).encode()).hexdigest()
    thumb = THUMB_DIR / f"{h}.jpg"
    try:
        if not thumb.exists() or img_path.stat().st_mtime > thumb.stat().st_mtime:
            cmd = [
                "ffmpeg", "-y", "-loglevel", "error",
                "-i", str(img_path),
                "-vf", "scale=240:150:force_original_aspect_ratio=increase,crop=240:150",
                "-update", "1",
                "-q:v", "3",
                str(thumb)
            ]
            subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass
    return img_path, thumb

with ThreadPoolExecutor(max_workers=8) as ex:
    processed = list(ex.map(ensure_thumbnail, images))

# Prepare input for rofi
lines = []
mapping = {}
for img_path, thumb_path in processed:
    rel = str(img_path.relative_to(WALL_DIR))
    display_name = rel
    lines.append(f"{display_name}\0icon\x1f{thumb_path}")
    mapping[display_name] = img_path

input_data = "\n".join(lines).encode("utf-8")

cmd = [
    "rofi",
    "-dmenu",
    "-show-icons",
    "-theme", str(ROFI_THEME),
    "-p", "🖼️ Wallpaper",
    "-i",
]

proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=False)
out, _ = proc.communicate(input=input_data)

chosen = out.decode("utf-8").strip()
if chosen and chosen in mapping:
    selected_path = mapping[chosen]
    subprocess.run([str(SWWW_SCRIPT), str(selected_path)])
