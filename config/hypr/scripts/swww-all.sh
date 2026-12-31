#!/usr/bin/env bash

# ──────────────────────────────────────────────
#   Dynamic Theme Switcher (Awww + Matugen)
# ──────────────────────────────────────────────

WALLPAPER="$1"

if [ -z "$WALLPAPER" ]; then
    echo "Usage: ./swww-all.sh /path/to/wallpaper.jpg"
    exit 1
fi

# Ensure daemon is running
if command -v awww-daemon &>/dev/null && ! pgrep -x awww-daemon &>/dev/null; then
    mkdir -p "$HOME/.cache/awww"
    nohup awww-daemon >/dev/null 2>&1 &
    sleep 0.5
elif command -v swww-daemon &>/dev/null && ! pgrep -x swww-daemon &>/dev/null; then
    mkdir -p "$HOME/.cache/swww"
    nohup swww-daemon >/dev/null 2>&1 &
    sleep 0.5
fi

# 1. Set Wallpaper
CUR_POS="0,0"
if command -v hyprctl &>/dev/null; then
    CUR_POS=$(hyprctl cursorpos 2>/dev/null || echo "0,0")
fi

if command -v swww &>/dev/null; then
    swww img "$WALLPAPER" --transition-type grow --transition-pos "$CUR_POS" --transition-duration 1.5 2>/dev/null || true
elif command -v awww &>/dev/null; then
    awww img "$WALLPAPER" --transition-type grow --transition-pos "$CUR_POS" --transition-duration 1.5 2>/dev/null || true
fi

# 2. Extract colors with Matugen
if command -v matugen &>/dev/null; then
    matugen image "$WALLPAPER" -c ~/.config/matugen/config.toml --source-color-index 0 2>/dev/null || true
fi

# 3. Reload Waybar
killall -SIGUSR2 waybar 2>/dev/null || true

# 4. Reload Kitty
killall -SIGUSR1 kitty 2>/dev/null || true

# 5. Reload Hyprland
if command -v hyprctl &>/dev/null; then
    hyprctl reload 2>/dev/null || true
fi

# 6. Reload Neovim
killall -SIGUSR1 nvim 2>/dev/null || true

# 7. Update Firefox colors (Pywalfox)
if command -v pywalfox &>/dev/null; then
    pywalfox update 2>/dev/null || true
fi

# 8. Notify
if command -v notify-send &>/dev/null; then
    notify-send "Theme Updated" "Colors extracted from $(basename "$WALLPAPER")" -i "$WALLPAPER" 2>/dev/null || true
fi
