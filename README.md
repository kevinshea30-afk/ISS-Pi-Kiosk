# ISS Pi Kiosk

[![License: MIT](https://img.shields.io/github/license/kevinshea30-afk/ISS-Pi-Kiosk)](LICENSE) ![Platform: Raspberry Pi](https://img.shields.io/badge/platform-Raspberry%20Pi-blue) [![CI](https://github.com/kevinshea30-afk/ISS-Pi-Kiosk/actions/workflows/ci.yml/badge.svg)](https://github.com/kevinshea30-afk/ISS-Pi-Kiosk/actions/workflows/ci.yml) ![Status: completed](https://img.shields.io/badge/status-completed%20and%20working-brightgreen)

A tiny kiosk that boots a Raspberry Pi Zero 2 W straight into NASA's **live ISS video**, on a small 3.5" SPI screen.
Power it on, wait about a minute, and the Space Station is on your desk. No desktop, no login prompt, no keyboard.

**Status: completed and working** (running 24/7 on the author's Pi).

![Waiting screen](opt/iss-stream/assets/waiting.png)

## What it does

* Plays a low-resolution (360p, H.264) YouTube live stream fullscreen on a **Hosyond 3.5" 480x320 SPI TFT** (ILI9486)
  using `mpv`'s DRM/KMS output. There is no X11/Wayland session, so it is light enough for a Zero 2 W (about 50 °C).
* Starts by itself at boot (systemd service). With `--boot-to-stream` it also hides the login prompt and boot text.
  About 45 s after power-on a "waiting" screen appears; the video starts at about 67 s, once Wi-Fi is up.
* **Self-healing:** if the stream drops, it reconnects; if a feed is dead it falls back to the next URL in `streams.txt`;
  small status screens (waiting / reconnecting / error) are shown on the panel meanwhile.
* `yt-dlp` updates itself weekly so YouTube changes don't break playback.

## Hardware and software

* Raspberry Pi Zero 2 W (other Pis should work) running **Raspberry Pi OS Lite, Bookworm** (tested on the 32-bit image)
* Hosyond 3.5" 480x320 SPI touch TFT HAT (a "piscreen"/ILI9486 style panel). Touch is not used.
* Wi-Fi or Ethernet, and a way to log in once (SSH or keyboard) for setup

## Install

1. Enable the SPI panel. In `/boot/firmware/config.txt` you need (this project does **not** edit that file):

   ```
   dtparam=spi=on
   dtoverlay=vc4-kms-v3d
   dtoverlay=piscreen,drm,speed=16000000,rotate=180
   ```

   `rotate=180` suits the author's mounting; change or remove it if your picture is upside down. Reboot and check that
   `/dev/dri/card1` exists (`ls /dev/dri`). If your panel is on a different card, set `DRM_DEVICE` in `config`.
2. Get the files and run the installer:

   ```bash
   sudo apt install -y git
   git clone https://github.com/kevinshea30-afk/ISS-Pi-Kiosk.git
   cd ISS-Pi-Kiosk
   sudo ./install.sh --boot-to-stream
   ```

   `install.sh` installs `mpv`, `ffmpeg` and `curl`, downloads the standalone `yt-dlp`, copies the player to
   `/opt/iss-stream`, installs and enables the systemd units (running as the user who called `sudo`; change it with
   `--user NAME`) and starts the stream. Use `--dry-run` first to see exactly what it would do, or `--no-start` to
   skip starting it. Without `--boot-to-stream` the login prompt and boot messages are left alone.
3. `sudo reboot` to test boot-to-stream.

> The installer was assembled from the steps used to build the original Pi and has an automated test
> (`tests/test_install.sh`), but it has not yet been run from scratch on a freshly flashed SD card. The kiosk files
> themselves are the ones running on the author's Pi.

### What `--boot-to-stream` changes

* `systemctl disable getty@tty1`: no login prompt on the panel. SSH still works, and a keyboard login is still on tty2 (Ctrl+Alt+F2).
* `/boot/firmware/cmdline.txt`: `console=tty1` is replaced by `console=tty3 quiet loglevel=3 logo.nologo vt.global_cursor_default=0`
  (backup saved as `cmdline.txt.bak-pre-kiosk`).
* A drop-in (`systemd/early-start.conf`) starts the player without waiting for the network. `play.sh` waits for the
  network itself and shows the waiting image meanwhile.

## Everyday use

```bash
sudo systemctl start iss-stream     # start now
sudo systemctl stop iss-stream      # stop and get the text console back
sudo systemctl restart iss-stream
sudo systemctl disable iss-stream   # don't start at boot
journalctl -u iss-stream -f         # live logs
```

### Change streams or quality

Edit `/opt/iss-stream/streams.txt` (one YouTube URL per line, tried in order) and/or `/opt/iss-stream/config`, then
`sudo systemctl restart iss-stream`. `FORMAT` in `config` selects the YouTube quality; the default prefers 360p H.264,
then 240p, then 480p. YouTube video IDs of live streams change from time to time: if nothing plays, replace the
`watch?v=` lines with the current URLs from NASA's YouTube channel. Your edits survive re-running `install.sh`.

### Smoother video?

SPI at 16 MHz with a 32-bit framebuffer can only refresh the panel a few times per second, so motion looks steppy.
Raising `speed=` in the `piscreen` overlay (for example `32000000`) often helps but needs a reboot and can glitch some
panels if set too high. Back up `config.txt` first.

### Sound

Off by default (the Zero 2 W has no headphone jack). Set `AUDIO=yes` in `config` if you add a USB or I2S sound device.

## Layout

| Path | What it is |
|---|---|
| `install.sh` | Installer / uninstaller (`--dry-run`, `--user`, `--boot-to-stream`, `--uninstall`) |
| `opt/iss-stream/play.sh` | The player loop: waits for the network, resolves the stream with `yt-dlp`, plays with `mpv`, retries and falls back |
| `opt/iss-stream/config`, `streams.txt` | Settings and the list of stream URLs |
| `opt/iss-stream/prepare-display.sh`, `restore-display.sh` | Release / return the framebuffer console so `mpv` can own the panel |
| `opt/iss-stream/show-status.sh`, `assets/` | Draw the waiting / reconnecting / error screens |
| `systemd/` | `iss-stream.service`, early-start drop-in, weekly `yt-dlp` update service and timer |
| `tests/test_install.sh` | Automated installer test (stubs apt/systemctl, uses a temp directory) |

## Uninstall

```bash
sudo ./install.sh --uninstall && sudo reboot
```

This removes the service and files and restores the original kernel command line and login prompt. The installed apt
packages and `yt-dlp` are left in place.

## Credits and license

Video is NASA's public live stream via YouTube; this project only plays it. [MIT](LICENSE) © 2026 Kevin Shea.
