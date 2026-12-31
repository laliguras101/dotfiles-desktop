#!/usr/bin/env bash

# Start wallpaper daemon (swww or awww)
if command -v swww-daemon &>/dev/null; then
    swww-daemon &
elif command -v awww-daemon &>/dev/null; then
    awww-daemon &
fi

sleep 0.5

# Initialize default wallpaper if available
ACTIVE_THEME="noro"
[ -f "$HOME/.config/hypr/.active-theme" ] && ACTIVE_THEME=$(cat "$HOME/.config/hypr/.active-theme" | tr '[:upper:]' '[:lower:]')

WALL_DIR="$HOME/wallpapers/$ACTIVE_THEME"
[ ! -d "$WALL_DIR" ] && WALL_DIR="$HOME/wallpapers"

WALLPAPER=$(find "$WALL_DIR" -maxdepth 1 -type f \( -name "*.jpg" -o -name "*.png" -o -name "*.webp" \) | head -n1)

if [ -n "$WALLPAPER" ] && [ -f "$HOME/.config/hypr/scripts/swww-all.sh" ]; then
    "$HOME/.config/hypr/scripts/swww-all.sh" "$WALLPAPER"
fi
