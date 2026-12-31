# Arch Linux + Hyprland Dotfiles

Full system configuration backup and automated fresh-install script for Arch Linux running **Hyprland** (Wayland) with the **Noro** theme, **Waybar**, **Rofi**, **Kitty**, **Dunst**, **Matugen**, and **cosmic-greeter**.

## Quick Start (Fresh Arch Install)

```bash
git clone <YOUR_REPO_URL> ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run   # preview changes first (optional)
./install.sh             # full restore
```

## Install Script Options

```text
./install.sh [OPTIONS]

  --all            Run all steps (default)
  --configs-only   Only restore dotfiles, ~/.config, ~/.local/share, and wallpapers
  --packages-only  Only configure pacman repos and install official/AUR packages
  --no-packages    Skip official pacman package installation
  --no-aur         Skip yay bootstrap and AUR package installation
  --no-plenty      Skip third-party [plenty] repo (spotifast)
  --no-etc         Skip /etc system config tweaks
  --no-services    Skip enabling systemd services
  --no-wallpapers  Skip copying wallpapers to ~/wallpapers
  --no-extensions  Skip Code-OSS extensions
  --dry-run        Preview actions without modifying the system
  -y, --yes        Skip confirmation prompts
```

Existing files in `$HOME` and `~/.config` are automatically backed up to `~/.dotfiles_backup_<timestamp>` before anything is overwritten.

## What's Included

| Path | Contents |
| --- | --- |
| `home/` | `.bashrc`, `.bash_profile`, `.profile`, `.gitconfig` |
| `config/` | `hypr`, `waybar`, `kitty`, `rofi`, `dunst`, `fastfetch`, `matugen`, `gtk-3.0`, `gtk-4.0`, `nvim`, `zed`, `superfile`, `thefuck`, `htop`, `waybar-module-music`, `spotifast`, `rusticmusic`, `gazeguard`, `brave/colors.css`, `autostart`, `obs-studio` (no stream keys/logs), `Code - OSS/User/settings.json`, `systemd/user/hermes-gateway.service`, and XDG/KDE rc files |
| `local/share/` | Custom `.desktop` entries (`applications/`) and `Matugen.colors` (`color-schemes/`) |
| `wallpapers/` | Complete `~/wallpapers` collection (112 MB) |
| `system/` | `/etc/systemd/zram-generator.conf`, `/etc/NetworkManager/conf.d/wifi_backend.conf`, and `pacman.conf.snippet` (`[multilib]`, `[plenty]`) |
| `packages/` | `pacman.txt` (92 official packages), `pacman-plenty.txt` (`spotifast`), `aur.txt` (7 AUR packages), `vscode-extensions.txt`, `services-system.txt`, `services-user.txt` |

## What's Intentionally Excluded (Security & Bloat)

- Credentials & keys: `.ssh/`, `.git-credentials`, `.emulator_console_auth_token`, `.pki/`, `~/.config/opencode/service.json`, OBS `service.json` (stream keys), `~/.config/tailscale/`
- Browser & app session data/caches: `BraveSoftware/`, `mozilla/`, `teams-for-linux/`, `Antigravity/`, `Antigravity IDE/`, `Hermes/`, `freecode-desktop/`, `Code - OSS/` (history & storage), `dconf/`, `pulse/`, `configstore/`, `Google/`
- History & temp files: `.bash_history`, `.viminfo`, `__pycache__/`, `*.tmp.*`, `*.cache`

## Updating This Backup

Whenever you tweak configs or install new packages:

```bash
cd ~/dotfiles
./backup.sh
git status
git diff
git add -A && git commit -m "Update dotfiles backup" && git push
```

## Hardware & Manual Post-Install Notes

- **Monitor & GPU (`config/hypr/hyprland.conf`)**: Currently tuned for `eDP-1, 2560x1600@60, 0x0, 1.25` and **NVIDIA RTX 4060 Mobile** (`nvidia-open`, `libva-nvidia-driver`, `LIBVA_DRIVER_NAME=nvidia`, `no_hardware_cursors = true`). Edit or remove those lines if restoring onto different hardware.
- **Third-party repo (`[plenty]`)**: Only used for `spotifast`. Pass `--no-plenty` to skip it.
- **User groups**: On the backed-up machine, the user belongs to `wheel` and `flutterusers` (add `docker` if you want rootless Docker CLI access).
- **Firewall**: `ufw.service` is enabled by the script; run `sudo ufw enable` after configuring your rules.
- **Optional external tools**: Rust (`rustup`), Flutter SDK, Zed, Hermes Agent (`~/.hermes`), Jarvis (`~/Applications/Jarvis.AppImage`), and GazeGuard (`~/GazeGuard`).
- **Base credits**: Desktop layout originally derived from [`low-sepecs-hyprland-dotfiles`](https://github.com/okyashgajjar/low-sepecs-hyprland-dotfiles), customized with the Noro theme and additional app configs.
