#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

source "$(dirname "${BASH_SOURCE[0]}")/rdas_common.sh"

require_command python3
require_command ffmpeg
require_command flock
require_command nice

# Defaults for older configuration files
VIDEO_BLEND_ENABLED="${VIDEO_BLEND_ENABLED:-1}"
VIDEO_BLEND_MAX_GAP_MIN="${VIDEO_BLEND_MAX_GAP_MIN:-30}"

FINAL="$OUTPUT_ROOT/${SATELLITE_NAME}_${VIDEO_HOURS}h.mp4"

if [[ "${1:-}" == "--test" ]]; then
    FINAL="$OUTPUT_ROOT/${SATELLITE_NAME}_${VIDEO_HOURS}h_blend-validation.mp4"
elif [[ -n "${1:-}" ]]; then
    echo "Usage: $0 [--test]" >&2
    exit 1
fi

# Allow only one video generation process
exec 9>"$LOCK_DIR/rdas_video.lock"
flock -n 9 || exit 0

nice -n 10 python3 - \
    "$FINAL" \
    "$ARCHIVE_DIR" \
    "$SATELLITE_NAME" \
    "$VIDEO_HOURS" \
    "$VIDEO_WIDTH" \
    "$VIDEO_HEIGHT" \
    "$VIDEO_INPUT_FPS" \
    "$VIDEO_OUTPUT_FPS" \
    "$VIDEO_BLEND_ENABLED" \
    "$VIDEO_BLEND_MAX_GAP_MIN" \
    "$CALLSIGN" \
    "$LOCATOR" \
    "$RX_BAND" \
    "$RX_FREQUENCY" \
    "$RX_SAMPLE_RATE" \
    "$RX_SYSTEM" <<'PY'
from pathlib import Path
from datetime import datetime, timezone, timedelta
import subprocess
import tempfile
import sys

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    raise SystemExit("ERROR: Pillow is required (python3-pil).")

(
    final, archive, satellite, hours,
    width, height, input_fps, output_fps,
    blend_enabled, max_gap,
    callsign, locator, rx_band, rx_frequency,
    rx_sample_rate, rx_system
) = sys.argv[1:]

try:
    hours = int(hours)
    W, H = int(width), int(height)
    input_fps = int(input_fps)
    output_fps = int(output_fps)
    blend_enabled = int(blend_enabled)
    max_gap = int(max_gap)
except ValueError:
    raise SystemExit("ERROR: Invalid numeric video configuration.")

if (
    hours <= 0 or W <= 0 or H <= 0
    or W % 2 or H % 2
    or input_fps <= 0 or output_fps <= 0
    or output_fps % input_fps
    or blend_enabled not in (0, 1)
    or max_gap < 0
):
    raise SystemExit("ERROR: Invalid video configuration.")

steps = output_fps // input_fps
final = Path(final)
archive = Path(archive)

now = datetime.now(timezone.utc)
cutoff = now - timedelta(hours=hours)
frames = []

# Select images within the configured UTC time window
for p in sorted(archive.glob(f"{satellite}_*_UTC.jpg")):
    try:
        stamp = p.name[len(satellite)+1:-8]
        t = datetime.strptime(
            stamp, "%Y-%m-%d_%H-%M"
        ).replace(tzinfo=timezone.utc)
    except ValueError:
        print(f"WARNING: Invalid timestamp: {p.name}",
              file=sys.stderr)
        continue

    if cutoff <= t <= now:
        frames.append((t, p))

if not frames:
    print(f"No images within the last {hours} hours.")
    raise SystemExit(0)

frames.sort(key=lambda item: item[0])

font = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

try:
    f36 = ImageFont.truetype(font, 36)
    f25 = ImageFont.truetype(font, 25)
except OSError:
    raise SystemExit("ERROR: DejaVu Sans font not found.")

def load(p):
    with Image.open(p) as im:
        im = im.convert("RGB")
        im.thumbnail((W, H), Image.Resampling.LANCZOS)
        out = Image.new("RGB", (W, H), "black")
        out.paste(im, ((W-im.width)//2, (H-im.height)//2))
        return out

def annotate(im, t):
    d = ImageDraw.Draw(im)

    d.text((40, 40), satellite.upper(),
           font=f36, fill="white", anchor="lt")

    d.text((40, 95), t.strftime("%Y-%m-%d %H:%M UTC"),
           font=f25, fill="white", anchor="lt")

    d.text((40, H-40), f"{callsign} | {locator}",
           font=f25, fill="white", anchor="lb")

    for y, s in [
        (110, f"{rx_band} | {rx_frequency}"),
        (75, f"RDAS | {rx_sample_rate}"),
        (40, rx_system)
    ]:
        d.text((W-40, H-y), s,
               font=f25, fill="white", anchor="rb")

print(f"Source images: {len(frames)}")
print(f"Frames per image: {steps}")
print(f"Smooth transitions: {'enabled' if blend_enabled else 'disabled'}")
print(f"Maximum transition gap: {max_gap} minutes")

# Stream RGB frames directly to FFmpeg
with tempfile.TemporaryDirectory(
    prefix=".video.", dir=final.parent
) as tmp:

    target = Path(tmp) / "video.mp4"
    a = load(frames[0][1])

    ff = subprocess.Popen([
        "ffmpeg", "-nostdin", "-loglevel", "warning",
        "-f", "rawvideo", "-pix_fmt", "rgb24",
        "-s", f"{W}x{H}",
        "-r", str(output_fps),
        "-i", "pipe:0",
        "-filter_threads", "1",
        "-vf", "setsar=1",
        "-c:v", "libx264", "-threads", "2",
        "-preset", "fast", "-crf", "18",
        "-pix_fmt", "yuv420p",
        "-movflags", "+faststart",
        str(target)
    ], stdin=subprocess.PIPE)

    try:
        for i, (t, p) in enumerate(frames):
            has_next = i+1 < len(frames)
            b = load(frames[i+1][1]) if has_next else a

            smooth = (
                blend_enabled and has_next
                and (frames[i+1][0] - t).total_seconds()
                <= max_gap * 60
            )

            for k in range(steps):
                alpha = k / steps if smooth else 0
                im = Image.blend(a, b, alpha)

                stamp = frames[i+1][0] if alpha >= 0.5 else t
                annotate(im, stamp)

                ff.stdin.write(im.tobytes())

            print(f"Image {i+1}/{len(frames)}", flush=True)
            a = b

        ff.stdin.close()
        rc = ff.wait()

    except BaseException:
        ff.kill()
        ff.wait()
        raise

    if rc != 0:
        raise SystemExit("ERROR: FFmpeg encoding failed.")

    if not target.is_file() or target.stat().st_size == 0:
        raise SystemExit("ERROR: No video generated.")

    # Atomically replace the previous video
    target.replace(final)

print(f"SUCCESS: {len(frames)} images in {final}")
PY
