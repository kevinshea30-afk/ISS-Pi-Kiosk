#!/bin/bash
# Blit a 480x320 PNG onto the ILI9486 framebuffer.
# Usage: show-status.sh /path/to/image.png [width] [height]
set -u
img=${1:-}
width=${2:-480}
height=${3:-320}
if [ -z "$img" ] || [ ! -f "$img" ]; then
    exit 0
fi
if [ ! -w /dev/fb0 ]; then
    exit 0
fi
ffmpeg -hide_banner -loglevel error -nostdin -y -i "$img" \
    -pix_fmt bgra -s "${width}x${height}" -f fbdev /dev/fb0 || true
