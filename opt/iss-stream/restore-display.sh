#!/bin/bash
# Return the framebuffer console to the SPI panel (root).
set -e
for vt in /sys/class/vtconsole/vtcon*; do
    if [ -f "$vt/name" ] && grep -q "frame buffer" "$vt/name" 2>/dev/null; then
        echo 1 > "$vt/bind" || true
    fi
done
exit 0
