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

    echo "Generating HD preview..."

    JPG_TMP="$(mktemp --suffix=.jpg "$DIR/.hd.XXXXXX")"

    if convert "$FINAL" \
        -resize "${VIDEO_WIDTH}x${VIDEO_HEIGHT}>" \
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
