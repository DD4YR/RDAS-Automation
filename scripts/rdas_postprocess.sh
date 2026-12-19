#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/rdas_common.sh"

DIR="$(realpath "${1:?Specify reception directory}")"

ALIGNED="$DIR/MSUGS_VIS_Aligned"
FINAL="$DIR/Natural_Color.png"
HD="$DIR/Natural_Color_HD.jpg"

require_command "$ALIGNER_BIN"
require_command "$SATDUMP_BIN"
require_command convert
require_command identify
require_command flock

# Allow only one postprocessing instance
exec 9>"$LOCK_DIR/rdas_postprocess.lock"
flock -n 9 || exit 75

TMP=""
JPG_TMP=""

cleanup() {
    [ -z "$TMP" ] || rm -rf -- "$TMP"
    [ -z "$JPG_TMP" ] || rm -f -- "$JPG_TMP"
}

trap cleanup EXIT

echo "Processing: $DIR"

# Generate HD preview
make_hd() {
    if [ -s "$HD" ]; then
        echo "HD image already exists."
        return 0
    fi

    local MASK="${HD_MASK_BOTTOM_PERCENT:-0}"
    local -a MASK_ARGS=()

    if [[ ! "$MASK" =~ ^([0-9]|[1-9][0-9])$ ]]; then
        echo "ERROR: Invalid HD_MASK_BOTTOM_PERCENT (expected 0-99)." >&2
        return 1
    fi

    if (( MASK > 0 )); then
        local DIM W H Y

        DIM="$(identify -ping \
            -format "%[fx:w] %[fx:h]" "$FINAL")" || return 1

        read -r W H <<< "$DIM"

        [[ "$W" =~ ^[1-9][0-9]*$ &&
           "$H" =~ ^[1-9][0-9]*$ ]] || return 1

        # Calculate dimensions after proportional resizing
        if (( W > VIDEO_WIDTH || H > VIDEO_HEIGHT )); then
            if (( W * VIDEO_HEIGHT <= H * VIDEO_WIDTH )); then
                W=$(((W * VIDEO_HEIGHT + H / 2) / H))
                H="$VIDEO_HEIGHT"
            else
                H=$(((H * VIDEO_WIDTH + W / 2) / W))
                W="$VIDEO_WIDTH"
            fi
        fi

        (( W > 0 && H > 0 )) || return 1

        # Mask bottom rows without changing image dimensions
        Y=$((H * (100 - MASK) / 100))

        echo "Masking bottom $MASK% of HD preview..."

        MASK_ARGS=(
            -gravity northwest
            -fill black -stroke none
            -draw "rectangle 0,$Y $((W-1)),$((H-1))"
        )
    fi

    echo "Generating HD preview..."

    JPG_TMP="$(mktemp --suffix=.jpg "$DIR/.hd.XXXXXX")"

    if convert "$FINAL" \
        -resize "${VIDEO_WIDTH}x${VIDEO_HEIGHT}>" \
        "${MASK_ARGS[@]}" \
        -depth 8 -strip -sampling-factor 4:4:4 \
        -quality "$JPEG_QUALITY" "$JPG_TMP" &&
        [ -s "$JPG_TMP" ] &&
        identify "$JPG_TMP" &&
        mv "$JPG_TMP" "$HD"
    then
        JPG_TMP=""
        echo "HD SUCCESS: $HD"
    else
        echo "ERROR: HD image generation failed."
        return 1
    fi
}

# Reuse existing composite
if [ -s "$FINAL" ]; then
    echo "Natural Color already exists."
    make_hd
    exit 0
fi

# Validate reception data
if [ ! -s "$DIR/dataset.json" ]; then
    echo "ERROR: dataset.json missing!"
    exit 1
fi

# Align visible channels
if [ ! -s "$ALIGNED/product.cbor" ]; then
    echo "Starting RDAS Aligner..."
    "$ALIGNER_BIN" -s "$SATELLITE" -d "$DIR/" -m generate
else
    echo "Alignment already exists."
fi

# Validate aligned products
for F in product.cbor MSUGS-VIS-1.png MSUGS-VIS-2.png MSUGS-VIS-3.png
do
    if [ ! -s "$ALIGNED/$F" ]; then
        echo "ERROR: $F missing!"
        exit 1
    fi
done

# Generate Natural Color composite
echo "Generating Natural Color..."

TMP="$(mktemp -d "$DIR/.composite.XXXXXX")"

env HOME="$SATDUMP_HOME" \
    XDG_CONFIG_HOME="$SATDUMP_CONFIG" \
    LD_LIBRARY_PATH="$SATDUMP_LIBS" \
    "$SATDUMP_BIN" process \
    "$ALIGNED/product.cbor" "$TMP"

# Validate generated composite
IMG="$TMP/msugs_vis_Natural_Color.png"

if [ ! -s "$IMG" ]; then
    echo "ERROR: No composite generated!"
    exit 1
fi

identify "$IMG"

mv "$IMG" "$FINAL"
rm -rf -- "$TMP"
TMP=""

make_hd

echo "SUCCESS: $FINAL"
