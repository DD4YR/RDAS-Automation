#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
export LC_ALL=C

source "$(dirname "${BASH_SOURCE[0]}")/rdas_common.sh"

require_command convert
require_command ffmpeg
require_command flock

FINAL="$OUTPUT_ROOT/${SATELLITE_NAME}_${VIDEO_HOURS}h.mp4"

# Allow only one video generation process
exec 9>"$LOCK_DIR/rdas_video.lock"
flock -n 9 || exit 0

NOW="$(date -u +%s)"
CUTOFF=$((NOW-VIDEO_HOURS*3600))

TMP="$(mktemp -d "$OUTPUT_ROOT/.video.XXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT

N=0

for IMG in "$ARCHIVE_DIR"/"${SATELLITE_NAME}"_*_UTC.jpg
do
    NAME="$(basename "$IMG")"
    TS="${NAME#${SATELLITE_NAME}_}"
    TS="${TS%_UTC.jpg}"
    DATE="${TS%_*}"
    TIME="${TS##*_}"
    TIME="${TIME/-/:}"

    # Skip invalid timestamps
    if ! EPOCH="$(date -u -d "$DATE $TIME" +%s 2>/dev/null)"; then
        echo "WARNING: Invalid timestamp: $NAME" >&2
        continue
    fi

    # Select images within the configured time window
    [ "$EPOCH" -ge "$CUTOFF" ] || continue
    [ "$EPOCH" -le "$NOW" ] || continue

    FRAME="$(printf '%06d' "$N")"

    convert -limit thread 2 "$IMG" \
      -resize "${VIDEO_WIDTH}x${VIDEO_HEIGHT}>" \
      -background black -gravity center \
      -extent "${VIDEO_WIDTH}x${VIDEO_HEIGHT}" \
      -font DejaVu-Sans -fill white \
      -gravity northwest \
      -pointsize 36 -annotate +40+40 "${SATELLITE_NAME^^}" \
      -pointsize 25 -annotate +40+95 "$DATE $TIME UTC" \
      -gravity southwest \
      -annotate +40+40 "$CALLSIGN | $LOCATOR" \
      -gravity southeast \
      -annotate +40+110 "$RX_BAND | $RX_FREQUENCY" \
      -annotate +40+75 "RDAS | $RX_SAMPLE_RATE" \
      -annotate +40+40 "$RX_SYSTEM" \
      "PNG24:$TMP/$FRAME.png"

    N=$((N+1))
    echo "Frame $N: $DATE $TIME UTC"
done

if [ "$N" -eq 0 ]; then
    echo "No images within the last $VIDEO_HOURS hours."
    exit 0
fi

# Encode time-lapse video
ffmpeg -nostdin -framerate "$VIDEO_INPUT_FPS" \
  -i "$TMP/%06d.png" \
  -vf "fps=$VIDEO_OUTPUT_FPS,setsar=1" \
  -filter_threads 1 \
  -c:v libx264 -threads 2 -preset fast \
  -crf 18 -pix_fmt yuv420p \
  -movflags +faststart \
  "$TMP/video.mp4"

# Atomically replace previous video
mv -f -- "$TMP/video.mp4" "$FINAL"

echo "SUCCESS: $N images in $FINAL"
