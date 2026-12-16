#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

source "$(dirname "${BASH_SOURCE[0]}")/rdas_common.sh"

require_command flock
require_command find

if [ ! -d "$RX_ROOT" ]; then
    echo "ERROR: Reception directory not found: $RX_ROOT" >&2
    exit 1
fi

# Allow only one scanner instance
exec 8>"$LOCK_DIR/rdas_scan.lock"
flock -n 8 || exit 0

for D in "$RX_ROOT"/*_elektro_rdas_bladerf_fpga_*/
do
    # Skip empty CADU files
    CADU="$D/elektro_rdas_bladerf_fpga.cadu"

    if [ -f "$CADU" ] && [ ! -s "$CADU" ]; then
        continue
    fi

    # Skip completed datasets
    if [ -s "$D/Natural_Color.png" ] &&
       [ -s "$D/Natural_Color_HD.jpg" ]; then
        continue
    fi

    # Skip previously failed datasets
    [ -f "$D/.rdas_failed" ] && continue

    # Validate raw data if composite is missing
    if [ ! -s "$D/Natural_Color.png" ]; then
        [ -s "$D/dataset.json" ] || continue

        READY=1

        for V in MSUGS_VIS1 MSUGS_VIS2
        do
            for F in product.cbor MSUGS-VIS-1.png MSUGS-VIS-2.png MSUGS-VIS-3.png
            do
                [ -s "$D/$V/$F" ] || READY=0
            done
        done

        [ "$READY" -eq 1 ] || continue
    fi

    # Wait until reception files are no longer changing
    RECENT="$(find "$D" -type f -mmin "-$READY_DELAY_MIN" -print -quit)" || continue
    [ -z "$RECENT" ] || continue

    echo "Ready: $(basename "$D")"

    # Process only when explicitly requested
    if [ "${1:-}" = "--run" ]; then
        if "$SCRIPT_DIR/rdas_postprocess.sh" "$D"; then
            exit 0
        else
            RC=$?

            # Postprocessor is temporarily busy
            if [ "$RC" -eq 75 ]; then
                echo "Postprocessor busy. Will retry later."
                exit 0
            fi

            echo "ERROR: Processing failed: $D"
            touch "$D/.rdas_failed"
            exit 1
        fi
    fi
done
