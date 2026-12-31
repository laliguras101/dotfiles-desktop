#!/usr/bin/env bash
set -euo pipefail

# ─────────────────────────────────────────────────────────────
#  Arch Linux + Hyprland Fresh-Install & Restore Script
#  Restores packages, AUR packages, /etc tweaks, dotfiles,
#  wallpapers, active theme symlinks, and systemd services.
# ─────────────────────────────────────────────────────────────

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles_backup_$(date +%Y%m%d_%H%M%S)"
ORIG_USER="undertaker86"

# Default options
DO_PACKAGES=true
DO_AUR=true
DO_PLENTY=true
DO_ETC=true
DO_CONFIGS=true
DO_WALLPAPERS=true
DO_SERVICES=true
DO_EXTENSIONS=true
DRY_RUN=false
ASSUME_YES=false

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

log()  { printf "${BLUE}[INFO]${NC} %s\n" "$*"; }
ok()   { printf "${GREEN}[OK]${NC} %s\n" "$*"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$*"; }
err()  { printf "${RED}[ERR]${NC} %s\n" "$*" >&2; }

usage() {
  cat << EOF
Usage: $(basename "$0") [OPTIONS]

Restore this Arch Linux + Hyprland setup on a fresh or existing installation.

Options:
  --all            Run all steps (default)
  --configs-only   Only restore home dotfiles, ~/.config, ~/.local/share, and wallpapers
  --packages-only  Only configure pacman repos and install official/AUR packages
  --no-packages    Skip official pacman package installation
  --no-aur         Skip yay bootstrap and AUR package installation
  --no-plenty      Skip third-party [plenty] repo (spotifast)
  --no-etc         Skip /etc system config tweaks
  --no-services    Skip enabling systemd services
  --no-wallpapers  Skip copying wallpapers to ~/wallpapers
  --no-extensions  Skip Code-OSS extensions
  --dry-run        Print what would be done without modifying the system
  -y, --yes        Skip confirmation prompts
  -h, --help       Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --all) ;;
    --configs-only)
      DO_PACKAGES=false; DO_AUR=false; DO_PLENTY=false
      DO_ETC=false; DO_SERVICES=false; DO_EXTENSIONS=false
      ;;
    --packages-only)
      DO_CONFIGS=false; DO_WALLPAPERS=false; DO_ETC=false; DO_SERVICES=false
      ;;
    --no-packages)   DO_PACKAGES=false ;;
    --no-aur)        DO_AUR=false ;;
    --no-plenty)     DO_PLENTY=false ;;
    --no-etc)        DO_ETC=false ;;
    --no-services)   DO_SERVICES=false ;;
    --no-wallpapers) DO_WALLPAPERS=false ;;
    --no-extensions) DO_EXTENSIONS=false ;;
    --dry-run)       DRY_RUN=true ;;
    -y|--yes)        ASSUME_YES=true ;;
    -h|--help)       usage; exit 0 ;;
    *) err "Unknown option: $1"; usage; exit 1 ;;
  esac
  shift
done

run() {
  if $DRY_RUN; then
    printf "${YELLOW}[DRY-RUN]${NC} %s\n" "$*"
  else
    "$@"
  fi
}

confirm() {
  local prompt="$1"
  if $ASSUME_YES || $DRY_RUN; then
    return 0
  fi
  read -r -p "$prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

read_pkg_list() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  grep -vE '^\s*(#|$)' "$file" || true
}

# Safety checks
if [[ "$EUID" -eq 0 ]]; then
  err "Do not run this script as root. Run it as your normal user (sudo will be used where needed)."
  exit 1
fi

if ! command -v pacman >/dev/null 2>&1; then
  if $DO_PACKAGES || $DO_AUR || $DO_ETC || $DO_SERVICES; then
    err "pacman not found. This script targets Arch Linux. Use --configs-only on other distros."
    exit 1
  fi
fi

printf "\n${BOLD}=== Arch Linux + Hyprland Dotfiles Restore ===${NC}\n"
log "Repo:       $REPO_DIR"
log "User:       $USER ($HOME)"
log "Packages:   $DO_PACKAGES | AUR: $DO_AUR | [plenty]: $DO_PLENTY"
log "Configs:    $DO_CONFIGS | Wallpapers: $DO_WALLPAPERS | /etc: $DO_ETC | Services: $DO_SERVICES"
log "Extensions: $DO_EXTENSIONS | Dry run: $DRY_RUN"
echo

if ! confirm "Proceed with restore?"; then
  log "Aborted."
  exit 0
fi

# ── 1. Configure pacman.conf ────────────────────────────────
configure_pacman() {
  local conf="/etc/pacman.conf"
  log "Checking $conf..."

  if $DRY_RUN; then
    log "[DRY-RUN] Would enable Color, ParallelDownloads = 5, and [multilib] in $conf"
    $DO_PLENTY && log "[DRY-RUN] Would add [plenty] repo if missing"
    return 0
  fi

  local changed=false
  sudo cp "$conf" "${conf}.bak.$(date +%Y%m%d_%H%M%S)"

  # Enable Color
  if grep -qE '^\s*#Color\b' "$conf"; then
    sudo sed -i 's/^\s*#Color\b/Color/' "$conf"
    changed=true
  fi

  # Enable ParallelDownloads = 5
  if grep -qE '^\s*#ParallelDownloads\b' "$conf"; then
    sudo sed -i 's/^\s*#ParallelDownloads.*/ParallelDownloads = 5/' "$conf"
    changed=true
  fi

  # Enable [multilib]
  if grep -qE '^#\[multilib\]' "$conf"; then
    sudo sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$conf"
    changed=true
    ok "Enabled [multilib] repository."
  fi

  # Optionally add [plenty] third-party repo (for spotifast)
  if $DO_PLENTY && ! grep -qE '^\[plenty\]' "$conf"; then
    if confirm "Add third-party [plenty] repository (https://pkgs.plenty.is/arch/\$arch) for spotifast?"; then
      printf '\n[plenty]\nSigLevel = Required\nServer = https://pkgs.plenty.is/arch/$arch\n' | sudo tee -a "$conf" >/dev/null
      changed=true
      ok "Added [plenty] repository."
    else
      warn "Skipping [plenty] repository and spotifast."
      DO_PLENTY=false
    fi
  fi

  if $changed; then
    sudo pacman -Syu --noconfirm || warn "pacman -Syu encountered an issue; review output above."
  fi
}

# ── 2. Install official packages ────────────────────────────
install_packages() {
  local pkgs=()
  mapfile -t pkgs < <(read_pkg_list "$REPO_DIR/packages/pacman.txt")

  if [[ ${#pkgs[@]} -gt 0 ]]; then
    log "Installing ${#pkgs[@]} official pacman packages..."
    if $DRY_RUN; then
      printf '%s\n' "${pkgs[@]}" | tr '\n' ' '; echo
    else
      sudo pacman -S --needed --noconfirm "${pkgs[@]}" || {
        warn "Some packages failed (possibly hardware-specific or renamed). Continuing..."
      }
    fi
  fi

  if $DO_PLENTY && [[ -s "$REPO_DIR/packages/pacman-plenty.txt" ]]; then
    local plenty_pkgs=()
    mapfile -t plenty_pkgs < <(read_pkg_list "$REPO_DIR/packages/pacman-plenty.txt")
    if [[ ${#plenty_pkgs[@]} -gt 0 ]]; then
      log "Installing [plenty] packages: ${plenty_pkgs[*]}"
      run sudo pacman -S --needed --noconfirm "${plenty_pkgs[@]}" || warn "Could not install [plenty] packages."
    fi
  fi
}

# ── 3. Bootstrap yay & install AUR packages ─────────────────
install_aur() {
  if ! command -v yay >/dev/null 2>&1; then
    log "yay not found. Bootstrapping yay from AUR..."
    run sudo pacman -S --needed --noconfirm base-devel git
    if ! $DRY_RUN; then
      local tmpdir
      tmpdir="$(mktemp -d)"
      git clone https://aur.archlinux.org/yay.git "$tmpdir/yay"
      (cd "$tmpdir/yay" && makepkg -si --noconfirm)
      rm -rf "$tmpdir"
      ok "yay installed."
    fi
  fi

  local aur_pkgs=()
  mapfile -t aur_pkgs < <(read_pkg_list "$REPO_DIR/packages/aur.txt")
  if [[ ${#aur_pkgs[@]} -gt 0 ]]; then
    log "Installing ${#aur_pkgs[@]} AUR packages..."
    if $DRY_RUN; then
      printf '%s\n' "${aur_pkgs[@]}" | tr '\n' ' '; echo
    else
      yay -S --needed --noconfirm "${aur_pkgs[@]}" || warn "Some AUR packages failed to install."
    fi
  fi
}

# ── 4. Apply /etc system configs ────────────────────────────
install_etc() {
  local etc_src="$REPO_DIR/system/etc"
  [[ -d "$etc_src" ]] || return 0
  log "Applying /etc system configs..."

  if [[ -f "$etc_src/systemd/zram-generator.conf" ]]; then
    run sudo install -Dm644 "$etc_src/systemd/zram-generator.conf" /etc/systemd/zram-generator.conf
  fi
  if [[ -f "$etc_src/NetworkManager/conf.d/wifi_backend.conf" ]]; then
    run sudo install -Dm644 "$etc_src/NetworkManager/conf.d/wifi_backend.conf" /etc/NetworkManager/conf.d/wifi_backend.conf
  fi
  ok "/etc tweaks applied."
}

# ── 5. Backup helper ────────────────────────────────────────
backup_path() {
  local target="$1"
  if [[ -e "$target" || -L "$target" ]]; then
    local rel="${target#"$HOME"/}"
    local dest="$BACKUP_DIR/$rel"
    run mkdir -p "$(dirname "$dest")"
    run cp -a "$target" "$dest"
  fi
}

# ── 6. Restore configs & dotfiles ───────────────────────────
install_configs() {
  log "Backing up any existing configs to $BACKUP_DIR..."

  # Home dotfiles
  for f in "$REPO_DIR"/home/.*; do
    [[ -f "$f" ]] || continue
    local base
    base="$(basename "$f")"
    backup_path "$HOME/$base"
    run cp -a "$f" "$HOME/$base"
  done

  # ~/.config directories and files
  run mkdir -p "$HOME/.config"
  shopt -s dotglob nullglob
  for item in "$REPO_DIR"/config/*; do
    local base
    base="$(basename "$item")"
    local target="$HOME/.config/$base"
    if [[ -d "$item" ]]; then
      backup_path "$target"
      run mkdir -p "$target"
      run rsync -a "$item/" "$target/"
    else
      backup_path "$target"
      run cp -a "$item" "$target"
    fi
  done
  shopt -u dotglob nullglob

  # ~/.local/share extras
  if [[ -d "$REPO_DIR/local/share/applications" ]]; then
    run mkdir -p "$HOME/.local/share/applications"
    run rsync -a "$REPO_DIR/local/share/applications/" "$HOME/.local/share/applications/"
  fi
  if [[ -d "$REPO_DIR/local/share/color-schemes" ]]; then
    run mkdir -p "$HOME/.local/share/color-schemes"
    run rsync -a "$REPO_DIR/local/share/color-schemes/" "$HOME/.local/share/color-schemes/"
  fi

  # Recreate active theme symlinks using $HOME (portable across usernames)
  log "Setting up active theme symlinks (Noro)..."
  run ln -sfn "$HOME/.config/hypr/themes/noro/theme.conf" "$HOME/.config/hypr/theme.conf"
  run ln -sfn "$HOME/.config/hypr/themes/noro/theme.lua"  "$HOME/.config/hypr/theme.lua"
  run ln -sfn "$HOME/.config/waybar/themes/noro/config.jsonc" "$HOME/.config/waybar/config.jsonc"
  run ln -sfn "$HOME/.config/waybar/themes/noro/style.css"    "$HOME/.config/waybar/style.css"
  run ln -sfn "$HOME/.config/rofi/themes/noro/launcher.rasi"  "$HOME/.config/rofi/active-launcher.rasi"
  run ln -sfn "$HOME/.config/rofi/themes/noro/scripts.rasi"   "$HOME/.config/rofi/active-scripts.rasi"

  # Ensure waybar theme colors.css symlinks point cleanly to ~/.config/waybar/colors.css
  if [[ -d "$HOME/.config/waybar/themes" ]]; then
    for theme_dir in "$HOME/.config/waybar/themes"/*/; do
      [[ -d "$theme_dir" ]] || continue
      run ln -sfn "$HOME/.config/waybar/colors.css" "${theme_dir}colors.css"
    done
  fi

  # Make all desktop scripts executable
  if ! $DRY_RUN; then
    for dir in "$HOME/.config/hypr/scripts" "$HOME/.config/waybar/scripts" "$HOME/.config/rofi/scripts"; do
      if [[ -d "$dir" ]]; then
        find "$dir" -type f \( -name '*.sh' -o -name '*.py' -o -name 'rofi-power-menu' \) -exec chmod +x {} +
      fi
    done
  fi

  # Adapt hardcoded /home/undertaker86 paths when restoring under a different username
  if [[ "$USER" != "$ORIG_USER" ]]; then
    log "Adapting /home/$ORIG_USER paths to $HOME..."
    local path_files=(
      "$HOME/.config/rusticmusic/config.toml"
      "$HOME/.config/gtk-3.0/bookmarks"
      "$HOME/.config/systemd/user/hermes-gateway.service"
      "$HOME/.config/autostart/jarvis.desktop"
      "$HOME/.bashrc"
      "$HOME/.bash_profile"
    )
    for pf in "${path_files[@]}"; do
      if [[ -f "$pf" ]]; then
        run sed -i "s|/home/${ORIG_USER}|${HOME}|g" "$pf"
      fi
    done
    for df in "$HOME/.local/share/applications"/*.desktop; do
      [[ -f "$df" ]] && run sed -i "s|/home/${ORIG_USER}|${HOME}|g" "$df"
    done
    if [[ -f "$HOME/.config/waybar/scripts/gazeguard-ctl.py" ]]; then
      run sed -i "s|/home/${ORIG_USER}|${HOME}|g" "$HOME/.config/waybar/scripts/gazeguard-ctl.py"
    fi
  fi

  # Ensure user directories exist
  if command -v xdg-user-dirs-update >/dev/null 2>&1; then
    run xdg-user-dirs-update
  fi

  ok "Configs and dotfiles restored."
}

# ── 7. Restore wallpapers ───────────────────────────────────
install_wallpapers() {
  if [[ -d "$REPO_DIR/wallpapers" ]]; then
    log "Copying wallpapers to $HOME/wallpapers..."
    run mkdir -p "$HOME/wallpapers"
    run rsync -a "$REPO_DIR/wallpapers/" "$HOME/wallpapers/"
    ok "Wallpapers restored."
  fi
}

# ── 8. Install Code-OSS extensions ──────────────────────────
install_extensions() {
  if ! command -v code >/dev/null 2>&1; then
    warn "code (Code-OSS) not found; skipping extensions."
    return 0
  fi
  local exts=()
  mapfile -t exts < <(read_pkg_list "$REPO_DIR/packages/vscode-extensions.txt")
  if [[ ${#exts[@]} -gt 0 ]]; then
    log "Installing Code-OSS extensions..."
    for ext in "${exts[@]}"; do
      run code --install-extension "$ext" --force || warn "Failed to install extension: $ext"
    done
  fi
}

# ── 9. Enable systemd services ──────────────────────────────
enable_services() {
  local sys_units=()
  mapfile -t sys_units < <(read_pkg_list "$REPO_DIR/packages/services-system.txt")
  for unit in "${sys_units[@]}"; do
    if $DRY_RUN; then
      log "[DRY-RUN] Would enable system service: $unit"
      continue
    fi
    if systemctl list-unit-files "$unit" >/dev/null 2>&1; then
      sudo systemctl enable "$unit" && ok "Enabled $unit" || warn "Failed to enable $unit"
    else
      warn "Unit not installed, skipping: $unit"
    fi
  done

  if [[ -f "$REPO_DIR/packages/services-user.txt" ]]; then
    local user_units=()
    mapfile -t user_units < <(read_pkg_list "$REPO_DIR/packages/services-user.txt")
    for unit in "${user_units[@]}"; do
      run systemctl --user enable "$unit" || warn "Could not enable user unit: $unit"
    done
  fi
}

# ── Execute selected steps ──────────────────────────────────
if $DO_PACKAGES; then
  configure_pacman
  install_packages
fi
$DO_AUR        && install_aur
$DO_ETC        && install_etc
$DO_CONFIGS    && install_configs
$DO_WALLPAPERS && install_wallpapers
$DO_EXTENSIONS && install_extensions
$DO_SERVICES   && enable_services

printf "\n${GREEN}${BOLD}=== Restore Complete! ===${NC}\n"
if ! $DRY_RUN && [[ -d "$BACKUP_DIR" ]]; then
  log "Previous configs were backed up to: $BACKUP_DIR"
fi
cat << 'EOF'

Next manual steps (as needed):
  1. Reboot (or start Hyprland) so cosmic-greeter, NVIDIA, zram, and PipeWire take effect.
  2. Review ~/.config/hypr/hyprland.conf:
     - Adjust monitor line (currently: eDP-1, 2560x1600@60, 0x0, 1.25)
     - Adjust/remove NVIDIA env vars if running on AMD/Intel-only hardware
  3. Enable firewall rules if using ufw:   sudo ufw enable
  4. Optional user groups (re-login after): sudo usermod -aG docker "$USER"
  5. Restore personal secrets manually (excluded from GitHub for safety):
     - ~/.ssh/ keys & ~/.git-credentials
     - Browser logins (Brave / Firefox)
     - OBS stream keys (service.json)
     - ~/.config/opencode/service.json
  6. Optional external apps referenced by .desktop files:
     - Rust toolchain (rustup), Flutter SDK, Zed, Hermes Agent, Jarvis, GazeGuard
  7. Run `systemctl --user enable --now hermes-gateway.service` only after installing ~/.hermes.
EOF
