#!/bin/bash
# Boot-to-ISS player for the Hosyond 3.5" SPI panel on a Pi Zero 2 W.
set -u

DIR=/opt/iss-stream
if [ ! -f "$DIR/config" ]; then
    DIR="$(cd "$(dirname "$0")" && pwd)"
fi

# shellcheck disable=SC1091
. "$DIR/config"

YTDLP=${YTDLP:-/usr/local/bin/yt-dlp}
STREAMS_FILE=${STREAMS_FILE:-$DIR/streams.txt}
FORMAT=${FORMAT:-'bv*[height<=360][vcodec^=avc]/bv*[height<=480][vcodec^=avc]/b'}
HWDEC=${HWDEC:-auto-copy}
AUDIO=${AUDIO:-no}
RETRY_SLEEP=${RETRY_SLEEP:-8}
DRM_DEVICE=${DRM_DEVICE:-/dev/dri/card1}
DRM_CONNECTOR=${DRM_CONNECTOR:-SPI-1}
DRM_FORMAT=${DRM_FORMAT:-xrgb8888}
DISPLAY_WIDTH=${DISPLAY_WIDTH:-480}
DISPLAY_HEIGHT=${DISPLAY_HEIGHT:-320}

export PATH="/usr/local/bin:/usr/bin:/bin"
log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

show_status() {
    local name=$1
    "$DIR/show-status.sh" "$DIR/assets/${name}.png" "$DISPLAY_WIDTH" "$DISPLAY_HEIGHT"
}

wait_for_network() {
    log "Waiting for network"
    show_status waiting
    for _ in $(seq 1 60); do
        if curl -sI --max-time 5 https://www.youtube.com >/dev/null 2>&1; then
            log "Network is up"
            return 0
        fi
        sleep 2
    done
    log "Network still not reachable, will keep trying anyway"
    return 1
}

list_streams() {
    # shellcheck disable=SC2013
    grep -E '^[[:space:]]*https?://' "$STREAMS_FILE" 2>/dev/null | sed 's/[[:space:]]*$//'
}

resolve_stream() {
    local page_url=$1
    # Prints: first line metadata, following line(s) media URL(s).
    "$YTDLP" --no-warnings --no-playlist --socket-timeout 25 \
        -f "$FORMAT" \
        --print "FORMAT %(format_id)s %(width)sx%(height)s %(fps)sfps %(vcodec)s" \
        -g "$page_url"
}

play_stream() {
    local page_url=$1
    local audio_args=(--no-audio)
    if [ "$AUDIO" = "yes" ]; then
        audio_args=(--ao=alsa)
    fi

    log "Resolving $page_url"
    local resolved meta media_url
    resolved=$(resolve_stream "$page_url") || {
        log "yt-dlp failed to resolve $page_url"
        return 1
    }
    meta=$(printf '%s\n' "$resolved" | grep '^FORMAT ' | head -1)
    media_url=$(printf '%s\n' "$resolved" | grep -E '^https?://' | head -1)
    if [ -z "$media_url" ]; then
        log "No media URL from yt-dlp for $page_url"
        return 1
    fi
    log "Starting mpv ${meta:-} hwdec=$HWDEC"

    # shellcheck disable=SC2016  # mpv (not the shell) expands these property names
    local status_msg='iss-stream: ${video-params/w}x${video-params/h} ${video-format} hwdec=${hwdec-current} fps=${estimated-vf-fps}'

    mpv \
        --vo=drm \
        --drm-device="$DRM_DEVICE" \
        --drm-connector="$DRM_CONNECTOR" \
        --drm-format="$DRM_FORMAT" \
        --hwdec="$HWDEC" \
        --hwdec-codecs=h264 \
        --fullscreen \
        "${audio_args[@]}" \
        --ytdl=no \
        --cache=yes \
        --cache-secs=8 \
        --demuxer-max-bytes=8M \
        --demuxer-readahead-secs=5 \
        --framedrop=vo \
        --video-latency-hacks=yes \
        --vd-lavc-threads=2 \
        --profile=sw-fast \
        --osd-level=0 --video-osd=no \
        --no-input-default-bindings \
        --no-input-terminal \
        --input-vo-keyboard=no \
        --keep-open=no \
        --force-window=yes \
        --msg-level=all=warn,vd=info,vo=info \
        --term-status-msg="$status_msg" \
        "$media_url"
    return $?
}

wait_for_network

fail_streak=0
while true; do
    played=0
    if [ ! -f "$STREAMS_FILE" ]; then
        log "Missing streams file: $STREAMS_FILE"
        show_status error
        sleep "$RETRY_SLEEP"
        continue
    fi

    while IFS= read -r url; do
        [ -n "$url" ] || continue
        if [ "$fail_streak" -gt 0 ]; then
            show_status reconnecting
        else
            show_status waiting
        fi
        log "Trying $url"
        start=$SECONDS
        play_stream "$url"
        rc=$?
        elapsed=$((SECONDS - start))
        played=1
        log "mpv exited rc=$rc after ${elapsed}s from $url"
        if [ "$elapsed" -ge 30 ]; then
            # It was playing for a while; prefer the first stream on the next pass.
            fail_streak=0
            break
        fi
        # Failed quickly: try the next fallback URL.
        fail_streak=$((fail_streak + 1))
    done < <(list_streams)

    if [ "$played" -eq 0 ]; then
        log "No usable stream URLs in $STREAMS_FILE"
        show_status error
        fail_streak=$((fail_streak + 1))
        sleep "$RETRY_SLEEP"
        continue
    fi

    if [ "$fail_streak" -ge 3 ]; then
        show_status error
    else
        show_status reconnecting
    fi
    log "Retrying in ${RETRY_SLEEP}s"
    sleep "$RETRY_SLEEP"
done
