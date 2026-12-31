#!/usr/bin/env bash
set -euo pipefail

# ─────────────────────────────────────────────────────────────
#  Re-sync live system configs & package lists into this repo
#  Usage: ./backup.sh
# ─────────────────────────────────────────────────────────────

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[INFO] Syncing home dotfiles..."
for f in .bashrc .bash_profile .profile .gitconfig; do
  [[ -f "$HOME/$f" ]] && cp -a "$HOME/$f" "$REPO_DIR/home/$f"
done

echo "[INFO] Syncing ~/.config directories..."
CONFIG_DIRS=(
  hypr waybar kitty rofi dunst fastfetch matugen
  gtk-3.0 gtk-4.0 nvim zed superfile thefuck htop
  waybar-module-music spotifast rusticmusic gazeguard
  brave autostart
)
for d in "${CONFIG_DIRS[@]}"; do
  if [[ -d "$HOME/.config/$d" ]]; then
    mkdir -p "$REPO_DIR/config/$d"
    rsync -a --delete \
      --exclude='__pycache__' \
      --exclude='*.tmp.*' \
      --exclude='*.pyc' \
      "$HOME/.config/$d/" "$REPO_DIR/config/$d/"
  fi
done
rm -rf "$REPO_DIR/config/gtk-4.0/assets" "$REPO_DIR/config/gtk-4.0/gtk.css" "$REPO_DIR/config/gtk-4.0/gtk-dark.css"

if [[ -f "$HOME/.config/Code - OSS/User/settings.json" ]]; then
  mkdir -p "$REPO_DIR/config/Code - OSS/User"
  cp -a "$HOME/.config/Code - OSS/User/settings.json" "$REPO_DIR/config/Code - OSS/User/settings.json"
fi

if [[ -d "$HOME/.config/obs-studio" ]]; then
  mkdir -p "$REPO_DIR/config/obs-studio"
  [[ -f "$HOME/.config/obs-studio/global.ini" ]] && cp -a "$HOME/.config/obs-studio/global.ini" "$REPO_DIR/config/obs-studio/"
  [[ -f "$HOME/.config/obs-studio/user.ini" ]] && cp -a "$HOME/.config/obs-studio/user.ini" "$REPO_DIR/config/obs-studio/"
  if [[ -d "$HOME/.config/obs-studio/basic" ]]; then
    rsync -a --delete --exclude='service.json' --exclude='*.bak' \
      "$HOME/.config/obs-studio/basic/" "$REPO_DIR/config/obs-studio/basic/"
  fi
fi

if [[ -f "$HOME/.config/systemd/user/hermes-gateway.service" ]]; then
  mkdir -p "$REPO_DIR/config/systemd/user"
  cp -a "$HOME/.config/systemd/user/hermes-gateway.service" "$REPO_DIR/config/systemd/user/"
fi

for f in mimeapps.list user-dirs.dirs user-dirs.locale dolphinrc baloofileinformationrc filetypesrc kiorc QtProject.conf; do
  [[ -f "$HOME/.config/$f" ]] && cp -a "$HOME/.config/$f" "$REPO_DIR/config/$f"
done

echo "[INFO] Syncing ~/.local/share extras..."
[[ -d "$HOME/.local/share/applications" ]] && rsync -a --delete --exclude='*.cache' "$HOME/.local/share/applications/" "$REPO_DIR/local/share/applications/"
[[ -d "$HOME/.local/share/color-schemes" ]] && rsync -a --delete "$HOME/.local/share/color-schemes/" "$REPO_DIR/local/share/color-schemes/"

echo "[INFO] Syncing ~/wallpapers..."
[[ -d "$HOME/wallpapers" ]] && rsync -a --delete "$HOME/wallpapers/" "$REPO_DIR/wallpapers/"

echo "[INFO] Syncing /etc tweaks..."
[[ -f /etc/systemd/zram-generator.conf ]] && cp -a /etc/systemd/zram-generator.conf "$REPO_DIR/system/etc/systemd/zram-generator.conf"
[[ -f /etc/NetworkManager/conf.d/wifi_backend.conf ]] && cp -a /etc/NetworkManager/conf.d/wifi_backend.conf "$REPO_DIR/system/etc/NetworkManager/conf.d/wifi_backend.conf"

echo "[INFO] Updating package & extension lists..."
PLENTY_PKGS=$(pacman -Sl plenty 2>/dev/null | awk '/\[installed\]/{print $2}' | sort -u || true)
if [[ -n "$PLENTY_PKGS" ]]; then
  printf '%s\n' "$PLENTY_PKGS" > "$REPO_DIR/packages/pacman-plenty.txt"
else
  : > "$REPO_DIR/packages/pacman-plenty.txt"
fi
if [[ -s "$REPO_DIR/packages/pacman-plenty.txt" ]]; then
  comm -23 <(pacman -Qqen | sort -u) <(sort -u "$REPO_DIR/packages/pacman-plenty.txt") > "$REPO_DIR/packages/pacman.txt"
else
  pacman -Qqen | sort -u > "$REPO_DIR/packages/pacman.txt"
fi
pacman -Qqem | grep -vxE 'yay|yay-debug' | sort -u > "$REPO_DIR/packages/aur.txt" || true
if command -v code >/dev/null 2>&1; then
  code --list-extensions 2>/dev/null | sort -u > "$REPO_DIR/packages/vscode-extensions.txt" || true
fi

# Convert absolute symlinks inside config/ to relative symlinks
python3 - "$REPO_DIR/config" "$HOME/.config" << 'PY'
import os, sys
repo_cfg, home_cfg = sys.argv[1], sys.argv[2]
for root, dirs, files in os.walk(repo_cfg):
    for name in dirs + files:
        p = os.path.join(root, name)
        if os.path.islink(p):
            target = os.readlink(p)
            if target.startswith(home_cfg + "/"):
                rel_target = target[len(home_cfg) + 1:]
                abs_in_repo = os.path.join(repo_cfg, rel_target)
                rel = os.path.relpath(abs_in_repo, os.path.dirname(p))
                os.unlink(p)
                os.symlink(rel, p)
PY

echo "[OK] Sync complete! Review with 'git status' and 'git diff', then commit & push."
