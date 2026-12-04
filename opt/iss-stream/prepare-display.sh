#!/bin/bash
# Unbind the framebuffer console so mpv can own the SPI panel (root).
set -e
for vt in /sys/class/vtconsole/vtcon*; do
    if [ -f "$vt/name" ] && grep -q "frame buffer" "$vt/name" 2>/dev/null; then
        echo 0 > "$vt/bind" || true
    fi
done
echo 0 > /sys/class/graphics/fbcon/cursor_blink 2>/dev/null || true
if [ -e /dev/tty1 ]; then
    setterm --cursor off --blank 0 --powerdown 0 < /dev/tty1 > /dev/tty1 2>/dev/null || true
fi
exit 0
