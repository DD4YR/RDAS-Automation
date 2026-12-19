# Troubleshooting

## 1. Configuration file not found

Make sure that the local configuration exists:

    cp config/rdas.conf.example config/rdas.conf

Edit the paths to match your installation.

An alternative configuration can be selected
using the RDAS_CONFIG environment variable.

## 2. Scanner does not detect a dataset

Check the following:

- RX_ROOT points to the correct reception directory.
- The reception directory name matches the expected
  Elektro RDAS FPGA pipeline naming convention.
- dataset.json exists and is not empty.
- Both MSUGS_VIS1 and MSUGS_VIS2 contain the
  required PNG images and product.cbor files.
- The CADU file, if present, is not empty.
- No files have been modified within READY_DELAY_MIN.
- No .rdas_failed marker exists.
- The final images have not already been generated.

Run the scanner without --run to check for
datasets considered ready for processing:

    scripts/rdas_scan.sh

## 3. RDAS Aligner fails

Check that ALIGNER_BIN points to a valid
executable or wrapper script.

Some installations require the aligner to be
started from its own working directory.

See INSTALLATION.md for a wrapper example.

Successful alignment should produce:

    MSUGS_VIS_Aligned/
        product.cbor
        MSUGS-VIS-1.png
        MSUGS-VIS-2.png
        MSUGS-VIS-3.png

## 4. SatDump fails to generate Natural Color

Check the following configuration parameters:

- SATDUMP_BIN
- SATDUMP_HOME
- SATDUMP_CONFIG
- SATDUMP_LIBS

The SatDump installation must support the
required MSU-GS Natural Color composite.

The automation expects the generated composite
to be named:

    msugs_vis_Natural_Color.png

A different SatDump version or composite
configuration may require script adjustments.

## 5. Failed dataset marker

If post-processing fails, the scanner creates:

    .rdas_failed

This prevents repeated processing attempts
of the same failed dataset.

After identifying and correcting the cause,
remove the marker from the affected dataset:

    rm /path/to/dataset/.rdas_failed

The scanner can then attempt processing again.

Do not remove the marker without investigating
the original error.

## 6. HD image generation fails

Check that ImageMagick is installed:

    convert -version
    identify -version

Verify that Natural_Color.png is readable
and sufficient disk space is available.

The reference installation uses ImageMagick 6
with the Q16 build.

Check HD_MASK_BOTTOM_PERCENT if masking fails.
The value must be an integer between 0 and 99.

### Calibration strips are still visible

The example configuration enables masking of the
bottom 5 percent of the HD preview:

    HD_MASK_BOTTOM_PERCENT=5

Increase or decrease this value if necessary.

Set the value to 0 to disable masking entirely.

The mask is applied only when a new HD JPEG
is generated. Existing previews are reused.

The full-resolution Natural_Color.png is never
modified by the masking operation.

To test a different mask setting, use a copied
reception dataset and rename its existing HD preview
before running the postprocessor again.

Do not remove or modify the full-resolution PNG.

Existing archive images are not automatically
updated when an HD preview is regenerated.

## 7. Collector does not archive an image

Check that:

- Natural_Color_HD.jpg exists and is not empty.
- The CADU file, if present, is not empty.
- The archive directory is writable.
- The corresponding archive filename does not
  already exist.

Existing archive images are not overwritten.

## 8. Video generation fails

Check FFmpeg and H.264 encoder availability:

    ffmpeg -version
    ffmpeg -encoders | grep libx264

Check Python and Pillow availability:

    python3 --version
    python3 -c 'import PIL; print(PIL.__version__)'

Check the required font file:

    ls -l /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf

On Ubuntu, missing dependencies can be installed with:

    sudo apt install python3 python3-pil fonts-dejavu-core

### Invalid video configuration

Check the following:

- VIDEO_HOURS must be a positive integer.
- VIDEO_WIDTH and VIDEO_HEIGHT must be positive
  even integers.
- VIDEO_INPUT_FPS and VIDEO_OUTPUT_FPS must be
  positive integers.
- VIDEO_OUTPUT_FPS must be an integer multiple
  of VIDEO_INPUT_FPS.
- VIDEO_BLEND_ENABLED must be 0 or 1.
- VIDEO_BLEND_MAX_GAP_MIN must be a non-negative
  integer.

The default video layout is optimized for
1920 x 1080 pixels.

### Missing images or empty video window

Only archive images with valid UTC timestamps
within the configured VIDEO_HOURS time window
are included.

The expected filename format is:

    Elektro-L3_YYYY-MM-DD_HH-MM_UTC.jpg

If no eligible images are available, no new
video is generated.

An existing video is retained.

Check that the filename prefix matches SATELLITE_NAME
and that the system clock is correct.

Images with timestamps in the future are excluded.

For older test datasets, increase VIDEO_HOURS
in the separate test configuration.

### Smooth transitions are not visible

Check that blending is enabled:

    VIDEO_BLEND_ENABLED=1

The default maximum interval between images is:

    VIDEO_BLEND_MAX_GAP_MIN=30

Larger gaps intentionally produce hard cuts.

If the input and output frame rates are identical,
there are no additional intermediate frames
available for blending.

To compare both video modes, use:

    scripts/rdas_video.sh --test

Change VIDEO_BLEND_ENABLED between test runs.

The test video uses the suffix
_blend-validation.mp4 and does not overwrite
the regular rolling time-lapse video.

The test output is replaced on each successful run.

### Video encoding is interrupted

The new video is encoded into a temporary file.

The existing output video is replaced only after
successful encoding.

Check the FFmpeg error messages, available disk
space and output directory permissions.

The video generator streams RGB frames directly
to FFmpeg without storing temporary PNG sequences.

## 9. Process locking

The scripts use flock to prevent overlapping
instances sharing the same lock directory.

The scanner, collector and video generator
exit normally when their respective lock is held.

The postprocessor returns exit code 75 when busy.

A lock file remaining on disk does not indicate
that a process is still running.

Do not delete lock files while automation
processes may be active.

## 10. Disk space and system load

Full-resolution satellite images and intermediate
processing files can require substantial disk space.

Check available disk space:

    df -h

Check archive size:

    du -sh output/

Monitor system load during image and video generation:

    top

The video generator internally uses nice to reduce
its CPU scheduling priority.

FFmpeg encoding is limited to two encoder threads
in the current implementation.

Video generation still requires CPU time and memory.

Reduced scheduling priority does not guarantee
uninterrupted reception on heavily loaded systems.

Monitor reception stability during initial testing.

The automation does not automatically delete
reception datasets or archived images.

## 11. Reporting issues

When reporting a problem, include:

- Linux distribution and version
- SatDump version and source revision
- RDAS Automation version or Git revision
- FPGA-Demod revision
- RDAS Aligner revision
- Python, Pillow, ImageMagick and FFmpeg versions
- Relevant processing and video configuration values
- Relevant script output or log messages
- Description of the affected dataset

Remove personal information and sensitive
local configuration details before sharing logs.
