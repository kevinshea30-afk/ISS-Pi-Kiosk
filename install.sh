#!/bin/bash
# ISS Pi Kiosk installer for Raspberry Pi OS Lite (Bookworm).
#
#   sudo ./install.sh [--user NAME] [--boot-to-stream] [--no-start] [--dry-run]
#   sudo ./install.sh --uninstall [--dry-run]
#
#   --user NAME        account that runs the player (default: the user who ran sudo)
#   --boot-to-stream   also skip the login prompt on the screen and hide the boot text
#                      (disables getty@tty1, quiet kernel command line, early-start drop-in)
#   --no-start         install and enable, but don't start the stream now
#   --dry-run          print what would be done, change nothing
#   --uninstall        stop and remove the service and undo --boot-to-stream
#
# The SPI display itself must already be set up in /boot/firmware/config.txt (see README.md). This script never
# edits config.txt.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# Paths can be overridden through the environment (used by the automated test).
DEST=${DEST:-/opt/iss-stream}
UNIT_DIR=${UNIT_DIR:-/etc/systemd/system}
CMDLINE=${CMDLINE:-/boot/firmware/cmdline.txt}
YTDLP_BIN=${YTDLP_BIN:-/usr/local/bin/yt-dlp}
QUIET_ARGS="console=tty3 quiet loglevel=3 logo.nologo vt.global_cursor_default=0"

USER_NAME=${SUDO_USER:-}
BOOT=0; START=1; DRY=0; UNINSTALL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --user) USER_NAME=${2:?--user needs a name}; shift ;;
    --boot-to-stream) BOOT=1 ;;
    --no-start) START=0 ;;
    --dry-run) DRY=1 ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

say()  { printf '\n==> %s\n' "$*"; }
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
run()  { if [ "$DRY" = 1 ]; then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }

[ "$DRY" = 1 ] || [ "$(id -u)" -eq 0 ] || fail "Run this with sudo:  sudo ./install.sh"

if [ "$UNINSTALL" = 1 ]; then
  say "Stopping and removing the ISS kiosk"
  run systemctl disable --now iss-stream.service yt-dlp-update.timer 2>/dev/null || true
  run rm -f "$UNIT_DIR/iss-stream.service" "$UNIT_DIR/yt-dlp-update.service" "$UNIT_DIR/yt-dlp-update.timer"
  run rm -rf "$UNIT_DIR/iss-stream.service.d"
  run systemctl daemon-reload
  run rm -rf "$DEST"
  if [ -f "$CMDLINE.bak-pre-kiosk" ]; then
    say "Restoring the original kernel command line"
    run cp "$CMDLINE.bak-pre-kiosk" "$CMDLINE"
  fi
  run systemctl enable getty@tty1.service 2>/dev/null || true
  say "Done. Reboot to get the normal login prompt back. (apt packages and yt-dlp were left in place.)"
  exit 0
fi

if [ -z "$USER_NAME" ] || [ "$USER_NAME" = root ]; then fail "Tell me which account should run the player:  sudo ./install.sh --user <name>"; fi
id "$USER_NAME" >/dev/null 2>&1 || fail "User '$USER_NAME' does not exist."
USER_HOME=$(getent passwd "$USER_NAME" | cut -d: -f6)

say "Installing packages (mpv, ffmpeg, curl)"
run apt-get update -qq
run apt-get install -y mpv ffmpeg curl ca-certificates

if [ ! -x "$YTDLP_BIN" ]; then
  say "Installing yt-dlp (standalone build) to /usr/local/bin"
  case "$(uname -m)" in
    armv7l|armv6l) ASSET=yt-dlp_linux_armv7l ;;
    aarch64) ASSET=yt-dlp_linux_aarch64 ;;
    x86_64) ASSET=yt-dlp_linux ;;
    *) fail "No standalone yt-dlp build for $(uname -m). Install yt-dlp yourself to /usr/local/bin/yt-dlp." ;;
  esac
  run curl -fL --retry 3 -o "$YTDLP_BIN" "https://github.com/yt-dlp/yt-dlp/releases/latest/download/$ASSET"
  run chmod 0755 "$YTDLP_BIN"
else
  echo "yt-dlp already installed, leaving it alone."
fi

say "Copying the player to $DEST"
run install -d -m 0755 "$DEST" "$DEST/assets"
for f in play.sh prepare-display.sh restore-display.sh show-status.sh; do
  run install -m 0755 "$HERE/opt/iss-stream/$f" "$DEST/$f"
done
run install -m 0644 "$HERE"/opt/iss-stream/assets/*.png "$DEST/assets/"
for f in config streams.txt; do   # your edits survive re-running the installer
  if [ -f "$DEST/$f" ]; then echo "Keeping your existing $DEST/$f"; else run install -m 0644 "$HERE/opt/iss-stream/$f" "$DEST/$f"; fi
done

say "Installing the systemd units (player runs as '$USER_NAME')"
if [ "$DRY" = 1 ]; then
  echo "[dry-run] sed -e s/@USER@/$USER_NAME/ -e s#@HOME@#$USER_HOME# systemd/iss-stream.service > $UNIT_DIR/iss-stream.service"
else
  sed -e "s/@USER@/$USER_NAME/g" -e "s#@HOME@#$USER_HOME#g" "$HERE/systemd/iss-stream.service" > "$UNIT_DIR/iss-stream.service"
  chmod 0644 "$UNIT_DIR/iss-stream.service"
fi
run install -m 0644 "$HERE/systemd/yt-dlp-update.service" "$HERE/systemd/yt-dlp-update.timer" "$UNIT_DIR/"

if [ "$BOOT" = 1 ]; then
  say "Boot straight to the stream (no login prompt, quiet boot)"
  run install -d -m 0755 "$UNIT_DIR/iss-stream.service.d"
  run install -m 0644 "$HERE/systemd/early-start.conf" "$UNIT_DIR/iss-stream.service.d/early-start.conf"
  run systemctl disable getty@tty1.service
  if [ -f "$CMDLINE" ] && ! grep -q "logo.nologo" "$CMDLINE"; then
    [ -f "$CMDLINE.bak-pre-kiosk" ] || run cp "$CMDLINE" "$CMDLINE.bak-pre-kiosk"
    if [ "$DRY" = 1 ]; then
      echo "[dry-run] replace 'console=tty1' with '$QUIET_ARGS' in $CMDLINE (backup: $CMDLINE.bak-pre-kiosk)"
    else
      sed -i "s/console=tty1/$QUIET_ARGS/" "$CMDLINE"
      grep -q "logo.nologo" "$CMDLINE" || echo "Note: $CMDLINE had no 'console=tty1'; add '$QUIET_ARGS' yourself if you want a quiet boot."
    fi
  fi
fi

run systemctl daemon-reload
run systemctl enable iss-stream.service yt-dlp-update.timer
if [ "$START" = 1 ]; then run systemctl restart iss-stream.service; fi

say "Done. Streams: $DEST/streams.txt   Settings: $DEST/config   Logs: journalctl -u iss-stream -f"
[ "$BOOT" = 1 ] && echo "Reboot to test the boot-to-stream behaviour: sudo reboot"
exit 0
