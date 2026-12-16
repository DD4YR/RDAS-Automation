# Installation Guide

## 1. Prerequisites

RDAS Automation requires an existing and functional
Elektro-L RDAS reception environment.

The reception system must already be capable of
generating SatDump RDAS datasets.

Required upstream projects:

- https://github.com/Digitelektro/FPGA-Demod
- https://github.com/Digitelektro/rdas_layer_aligner/
- https://github.com/Nuand/bladeRF
- https://github.com/SatDump/SatDump

Follow the respective upstream documentation for
installation and compilation.

## 2. System dependencies

The reference platform is Ubuntu 24.04 LTS.

Install the required system packages:

    sudo apt update
    sudo apt install bash coreutils findutils util-linux \
        imagemagick ffmpeg fonts-dejavu-core git

FFmpeg must support the libx264 encoder.

## 3. Clone the repository

    git clone https://github.com/DD4YR/RDAS-Automation.git
    cd RDAS-Automation

Ensure that the scripts are executable:

    chmod +x scripts/*.sh

## 4. Local configuration

Create your personal configuration file:

    cp config/rdas.conf.example config/rdas.conf

Edit the configuration:

    nano config/rdas.conf

### Reception environment

- FPGA_ROOT: Root directory of the reception installation
- RX_ROOT: Directory containing received RDAS datasets
- ALIGNER_BIN: RDAS Aligner executable or wrapper
- SATDUMP_BIN: Compatible SatDump executable
- SATDUMP_HOME: Dedicated SatDump processing environment
- SATDUMP_CONFIG: SatDump configuration directory
- SATDUMP_LIBS: Required shared library search paths

### Output directories

- OUTPUT_ROOT: Main output directory
- ARCHIVE_DIR: HD image archive
- LOCK_DIR: Process lock files
- LOG_DIR: Log files

Output directories are created automatically.

### Station information

- SATELLITE: Satellite identifier used by the aligner
- SATELLITE_NAME: Satellite name used in output files
- CALLSIGN: Amateur radio callsign
- LOCATOR: Maidenhead locator
- RX_BAND: Reception frequency band
- RX_FREQUENCY: Reception frequency
- RX_SAMPLE_RATE: SDR sample rate
- RX_SYSTEM: Reception system description

### Processing parameters

- READY_DELAY_MIN: Minimum file inactivity period
- JPEG_QUALITY: JPEG compression quality
- VIDEO_HOURS: Rolling video time window
- VIDEO_INPUT_FPS: Satellite images per second
- VIDEO_OUTPUT_FPS: Encoded video frame rate
- VIDEO_WIDTH: Video width
- VIDEO_HEIGHT: Video height

The default video layout is optimized for 1920 x 1080.

## 5. RDAS Aligner wrapper

Some RDAS Aligner installations require a specific
working directory to locate configuration files
and additional resources.

In this case, create a local wrapper script:

    #!/usr/bin/env bash
    set -euo pipefail

    cd "$HOME/rdas_layer_aligner/rdas_layer_aligner"
    exec ./build/rdas_aligner "$@"

Make the wrapper executable and configure ALIGNER_BIN
to point to its absolute path.

## 6. Initial configuration test

From the repository directory, run:

    bash -c '
    set -euo pipefail
    source scripts/rdas_common.sh
    for CMD in "$ALIGNER_BIN" "$SATDUMP_BIN" \
        convert identify ffmpeg flock
    do
        require_command "$CMD"
        echo "OK: $CMD"
    done
    '

All required commands should be available.

## 7. Manual operation

Before enabling automated processing, use a separate
test configuration and copied reception datasets.

Check for completed datasets without processing:

    scripts/rdas_scan.sh

Process one completed dataset:

    scripts/rdas_scan.sh --run

Collect completed HD images:

    scripts/rdas_collect.sh

Generate the rolling time-lapse video:

    nice -n 10 scripts/rdas_video.sh

## 8. Alternative configuration

An alternative configuration file can be selected
using the RDAS_CONFIG environment variable.

Example:

    RDAS_CONFIG=/path/to/test.conf scripts/rdas_scan.sh

This allows separate production and test environments.

## 9. Automated operation

After successful manual validation, the scripts can
be scheduled using cron.

See examples/crontab.example for a sample configuration.

Do not enable multiple automation installations
against the same reception directory.

## 10. Important notes

- The postprocessor writes generated images into
  the reception dataset directory.
- Existing completed images are reused.
- Failed datasets are marked with .rdas_failed.
- Process locking prevents overlapping instances
  using the same lock directory.
- The reception data and generated images are not
  automatically deleted.
- Monitor available disk space regularly.
- Keep local configuration files outside version control.
- Test new configurations before unattended operation.

The reference implementation has been validated
with Elektro-L3 RDAS data under Ubuntu 24.04 LTS.
