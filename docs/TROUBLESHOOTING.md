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

Check the required font:

    fc-match DejaVu-Sans

Only archive images with valid UTC timestamps
within the configured VIDEO_HOURS time window
are included.

The expected filename format is:

    Elektro-L3_YYYY-MM-DD_HH-MM_UTC.jpg

If no eligible images are available, no new
video is generated.

An existing video is retained.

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

Video generation can be started with reduced
CPU scheduling priority:

    nice -n 10 scripts/rdas_video.sh

The automation does not automatically delete
reception datasets or archived images.

## 11. Reporting issues

When reporting a problem, include:

- Linux distribution and version
- SatDump version and source revision
- FPGA-Demod revision
- RDAS Aligner revision
- Relevant script output or log messages
- Description of the affected dataset

Remove personal information and sensitive
local configuration details before sharing logs.
