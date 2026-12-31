#!/usr/bin/env bash
ACTIVE_THEME=$(cat "$HOME/.config/hypr/.active-theme" 2>/dev/null || echo "")
exec python3 "$HOME/.config/hypr/scripts/wall-selector.py" "$ACTIVE_THEME"
