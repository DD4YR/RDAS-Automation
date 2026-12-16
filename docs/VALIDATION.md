# Validation and Test Results

## 1. Reference environment

Validation date: 2026-12-16

Hardware and operating system:

- MSI GL75 Leopard
- Intel Core i7-10750H
- NVIDIA GeForce GTX 1660 Ti
- Ubuntu 24.04 LTS
- bladeRF 2.0 micro xA4
- FPGA-based RDAS demodulation

Reception parameters:

- Satellite: Elektro-L3
- Reception band: X-Band
- Reception frequency: 7500 MHz
- SDR sample rate: 55 MSPS

## 2. Upstream software revisions

| Project | Git commit |
| --- | --- |
| FPGA-Demod | c08ab6c |
| bladeRF | fcf94233 |
| RDAS Layer Aligner | 3ba7ee2 |
| SatDump | 1aedd602055c154401384a8cc7876713bb371254 |

Additional software:

- ImageMagick 6.9.12-98 Q16
- FFmpeg 6.1.1 with libx264
- Custom SatDump build with local modifications

The local SatDump source checkout contains a scheduler
modification in:

    src-core/common/tracking/scheduler/passes.cpp

Local changes: 62 insertions and 11 deletions.

The scheduler modification is not distributed
with RDAS Automation.

The source revision was verified using Git.
The exact correspondence between the installed
binary and the current source checkout has not
been independently verified.

## 3. Test methodology

A real reception dataset was copied from the
operational reception system into a separate
test directory.

The test environment used separate:

- Reception datasets
- Configuration files
- SatDump user configuration
- RDAS Aligner installation
- Output directories
- Process lock files

The existing SatDump executable and shared
libraries were reused.

The operational reception system and its
cron configuration remained unchanged.

## 4. Reference dataset

Satellite: Elektro-L3

Reception timestamp: 2026-12-16 08:29 UTC

The original generated images were preserved
for comparison.

The complete post-processing workflow was then
executed again using the new automation scripts.

## 5. Image reproducibility

### Full-resolution Natural Color image

- Format: PNG
- Resolution: 12008 x 13594 pixels
- Bit depth: 16 bits
- File size: approximately 583 MiB

SHA-256:

    942a85153812d8ba77583095e0ff92f5b7dfb3a1641a3d4451e7723c39e6335b

### HD preview image

- Format: JPEG
- Resolution: 954 x 1080 pixels
- File size: 144867 bytes
- JPEG quality setting: 92

SHA-256:

    24250e6d67e66708bd707294892bf4dd47da25a4113f5403cbc39a85db3ab340

Both regenerated images were byte-for-byte
identical to their original reference images.

This result applies to the tested dataset
and software environment.

## 6. Time-lapse video validation

A rolling time-lapse video was generated
from 35 real satellite images.

| Parameter | Result |
| --- | --- |
| Source images | 35 |
| Resolution | 1920 x 1080 |
| Codec | H.264 |
| Input frame rate | 4 fps |
| Output frame rate | 24 fps |
| Encoded frames | 210 |
| Duration | 8.75 seconds |
| File size | 2029376 bytes |

All measured video parameters matched
the configured values.

## 7. Functional test results

| Test | Result |
| --- | --- |
| Central configuration | PASS |
| Dataset detection | PASS |
| RDAS channel alignment | PASS |
| Natural Color generation | PASS |
| HD JPEG generation | PASS |
| Automated post-processing | PASS |
| Reference image reproducibility | PASS |
| Central image archive | PASS |
| Duplicate archive prevention | PASS |
| Multi-image video generation | PASS |
| Empty CADU rejection by collector | PASS |
| Postprocessor lock handling | PASS |

The postprocessor returned exit code 75
when its process lock was already held.

## 8. Validation limitations

The tests were performed on a single
hardware and software configuration.

The test environment shared the existing
SatDump binaries and libraries.

A clean installation on a different
computer has not yet been validated.

Compatibility with other satellites
and reception pipelines remains untested.

Additional validation is required for:

- All remaining lock contention scenarios
- Scanner handling of a busy postprocessor
- Visual verification of video overlays
- Long-term unattended operation of this version

## 9. Conclusion

The initial portable automation scripts
successfully reproduced the image processing
results of the original operational installation.

No script corrections were required during
the documented functional tests.

The results provide a reference baseline
for future development and external testing.
