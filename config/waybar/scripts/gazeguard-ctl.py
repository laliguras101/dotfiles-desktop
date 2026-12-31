#!/usr/bin/env python3
"""
GazeGuard Waybar Controller
Manages starting, pausing/resuming, and stopping GazeGuard from Waybar.
Outputs JSON for custom Waybar modules.
"""

import sys
import os
import socket
import json
import subprocess
import time
from pathlib import Path

SOCKET_PATHS = [
    Path.home() / ".config" / "gazeguard" / "gazeguard.sock",
    Path.home() / "GazeGuard" / ".config" / "gazeguard.sock",
    Path("/tmp/gazeguard/gazeguard.sock")
]

GAZEGUARD_DIR = Path.home() / "GazeGuard"
GAZEGUARD_PYTHON = GAZEGUARD_DIR / "venv" / "bin" / "python"


def get_socket_path():
    for p in SOCKET_PATHS:
        if p.exists():
            return p
    return SOCKET_PATHS[0]


def send_ipc(command, timeout=0.5):
    sock_path = get_socket_path()
    if not sock_path.exists():
        return None
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(timeout)
        s.connect(str(sock_path))
        s.sendall(f"{command.strip()}\n".encode("utf-8"))
        resp = s.recv(1024).decode("utf-8").strip()
        s.close()
        return resp
    except Exception:
        return None


def is_running():
    resp = send_ipc("PING", timeout=0.2)
    if resp == "PONG":
        return True
    try:
        res = subprocess.run(["pgrep", "-f", "GazeGuard/main.py"], capture_output=True, text=True)
        return bool(res.stdout.strip())
    except Exception:
        return False


def get_status():
    if not is_running():
        return "STOPPED"
    resp = send_ipc("STATUS", timeout=0.3)
    if resp:
        return resp.strip()
    return "ACTIVE"


def refresh_waybar():
    try:
        subprocess.run(["pkill", "-RTMIN+11", "waybar"], capture_output=True)
    except Exception:
        pass


def action_start():
    if is_running():
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-high", "GazeGuard", "Already running"])
    else:
        # Clean stale socket
        sock_path = get_socket_path()
        if sock_path.exists():
            try:
                sock_path.unlink()
            except Exception:
                pass
        subprocess.Popen(
            "/bin/bash -c 'cd /home/undertaker86/GazeGuard && nohup venv/bin/python main.py >/dev/null 2>&1 &'",
            shell=True,
            start_new_session=True
        )
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-high", "GazeGuard", "Starting GazeGuard..."])
        time.sleep(1.0)
    refresh_waybar()


def action_pause():
    if not is_running():
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-low", "GazeGuard", "Not running"])
        return
    st = get_status()
    if st == "PAUSED":
        send_ipc("RESUME")
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-high", "GazeGuard", "Resumed tracking"])
    else:
        send_ipc("PAUSE:0")
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-medium", "GazeGuard", "Paused tracking"])
    refresh_waybar()


def action_kill():
    if not is_running():
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-low", "GazeGuard", "GazeGuard is not running"])
        subprocess.run(["pkill", "-f", "GazeGuard/main.py"], capture_output=True)
        subprocess.run(["pkill", "-f", "GazeGuard/ui/tray.py"], capture_output=True)
    else:
        send_ipc("QUIT", timeout=0.5)
        time.sleep(0.3)
        subprocess.run(["pkill", "-f", "GazeGuard/main.py"], capture_output=True)
        subprocess.run(["pkill", "-f", "GazeGuard/ui/tray.py"], capture_output=True)
        sock_path = get_socket_path()
        if sock_path.exists():
            try:
                sock_path.unlink()
            except Exception:
                pass
        subprocess.run(["notify-send", "-a", "GazeGuard", "-i", "security-low", "GazeGuard", "GazeGuard stopped"])
    refresh_waybar()


def status_start():
    st = get_status()
    if st in ("ACTIVE", "DISABLED", "BOSS_BLUR"):
        data = {
            "text": "󰈒",
            "tooltip": f"GazeGuard: Active ({st})\nClick: Focus/Running",
            "class": "running"
        }
    elif st == "PAUSED":
        data = {
            "text": "󰈒",
            "tooltip": "GazeGuard: Paused\nClick: Already running (paused)",
            "class": "paused"
        }
    else:
        data = {
            "text": "",
            "tooltip": "GazeGuard: Stopped\nClick: Start GazeGuard",
            "class": "stopped"
        }
    print(json.dumps(data))


def status_pause():
    st = get_status()
    if st == "PAUSED":
        data = {
            "text": "",
            "tooltip": "GazeGuard: Paused\nClick: Resume Tracking",
            "class": "paused"
        }
    elif st in ("ACTIVE", "DISABLED", "BOSS_BLUR"):
        data = {
            "text": "",
            "tooltip": "GazeGuard: Active\nClick: Pause Tracking",
            "class": "active"
        }
    else:
        data = {
            "text": "",
            "tooltip": "GazeGuard: Stopped\n(Not running)",
            "class": "stopped"
        }
    print(json.dumps(data))


def status_kill():
    st = get_status()
    if st != "STOPPED":
        data = {
            "text": "",
            "tooltip": "GazeGuard: Running\nClick: Stop/Kill GazeGuard",
            "class": "running"
        }
    else:
        data = {
            "text": "",
            "tooltip": "GazeGuard: Stopped",
            "class": "stopped"
        }
    print(json.dumps(data))


def main():
    if len(sys.argv) < 2:
        print("Usage: gazeguard-ctl.py [start|pause|kill|status-start|status-pause|status-kill]")
        sys.exit(1)

    cmd = sys.argv[1].lower()
    if cmd == "start":
        action_start()
    elif cmd == "pause":
        action_pause()
    elif cmd == "kill":
        action_kill()
    elif cmd == "status-start":
        status_start()
    elif cmd == "status-pause":
        status_pause()
    elif cmd == "status-kill":
        status_kill()
    elif cmd == "status":
        print(get_status())
    else:
        print(f"Unknown command: {cmd}")
        sys.exit(1)


if __name__ == "__main__":
    main()
