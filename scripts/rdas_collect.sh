#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

source "$(dirname "${BASH_SOURCE[0]}")/rdas_common.sh"

require_command flock

if [ ! -d "$RX_ROOT" ]; then
    echo "ERROR: Reception directory not found: $RX_ROOT" >&2
    exit 1
fi

# Allow only one collector instance
exec 9>"$LOCK_DIR/rdas_collect.lock"
flock -n 9 || exit 0

N=0
TMP=""

trap '[ -z "$TMP" ] || rm -f -- "$TMP"' EXIT

for D in "$RX_ROOT"/*_elektro_rdas_bladerf_fpga_*/
do
    # Skip empty CADU files
    CADU="$D/elektro_rdas_bladerf_fpga.cadu"

    if [ -f "$CADU" ] && [ ! -s "$CADU" ]; then
        continue
    fi

    # Check for available HD image
    SRC="$D/Natural_Color_HD.jpg"
    [ -s "$SRC" ] || continue

    # Extract UTC timestamp
    NAME="$(basename "$D")"
    TS="${NAME%%_elektro_rdas_bladerf_fpga_*}"
    TARGET="$ARCHIVE_DIR/${SATELLITE_NAME}_${TS}_UTC.jpg"

    # Prevent duplicate images
    [ -e "$TARGET" ] && continue

    # Copy image atomically into archive
    TMP="$(mktemp "$ARCHIVE_DIR/.collect.XXXXXX")"
    cp -p -- "$SRC" "$TMP"
    mv -T -- "$TMP" "$TARGET"
    TMP=""

    echo "New: $(basename "$TARGET")"
    N=$((N+1))
done

echo "$N new images added to archive."
