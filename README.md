# cuvis.r <picture class="cttir-readme-logo"><source class="cttir-logo-dark-source" media="(prefers-color-scheme: dark)" srcset="man/figures/logo-with-name-dark.png" /><img src="man/figures/logo-with-name.png" align="right" alt="cuvis.r logo" width="120" height="139" /></picture>


<!-- badges: start -->
[![R-CMD-check](https://github.com/CTTIR/cuvis.r/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/CTTIR/cuvis.r/actions/workflows/R-CMD-check.yaml)
[![pkgdown](https://github.com/CTTIR/cuvis.r/actions/workflows/pkgdown.yaml/badge.svg)](https://cttir.github.io/cuvis.r/)
[![Codecov test coverage](https://codecov.io/gh/CTTIR/cuvis.r/branch/main/graph/badge.svg)](https://app.codecov.io/gh/CTTIR/cuvis.r?branch=main)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
<!-- badges: end -->

Zenodo DOI reserved for the release: `10.5281/zenodo.21889930` (not yet published).

[CTTIR](https://cttir.github.io/website/) · [Hyperspectral imaging](https://cttir.github.io/website/projects/hsi-tissue-characterization/) · [hyperloom](https://github.com/CTTIR/hyperloom)

**cuvis.r** provides R bindings to the [Cubert CUVIS SDK](https://cubert-hyperspectral.com/en/knowledge/cuvis-sdk/)
for reading, calibrating, and exporting hyperspectral data from Cubert cameras.

This is the R equivalent of [cuvis.python](https://github.com/cubert-hyperspectral/cuvis.python).

## Quickstart

Check whether this installation can call the SDK. With a linked build,
set `CUVIS_RECORDING` to a local recording and run this in a fresh R process.
The first read inspects one physical slot without changing its processing mode.

```r
library(cuvis.r)
path <- Sys.getenv("CUVIS_RECORDING")
cuvis_available()
if (cuvis_available() && file.exists(path)) {
  cuvis_init()
  tryCatch({
    session <- cuvis_session(path)
    index <- cuvis_slot_index(session, slots = 1L)
    print(index[c("slot", "status", "capture_time_ms", "frame_flags")])
    if (index$status == "ok") {
      tile <- cuvis_read_slot(session, 1L, rows = 1L, cols = 1L)
      print(tile$status)
      if (tile$status == "ok") print(dim(tile$values))
    }
  }, finally = cuvis_shutdown())
}
```

A missing slot or unavailable cube stays explicit. Use the channel inventory
and quality flags to decide what can be analysed. Start a new R process after
SDK shutdown.

## Guides

| Guide | What you will learn |
|:--|:--|
| [Read a recording](https://github.com/CTTIR/cuvis.r/blob/main/vignettes/cuvis-r-intro.Rmd) | Map supported pixels, preserve gaps and check time order in a recording. |
| [Calibrate a measurement](https://github.com/CTTIR/cuvis.r/blob/main/vignettes/cuvis-r-calibration.Rmd) | Measure reference sensitivity and compare original and effective quality. |
| [Recorded replay](https://github.com/CTTIR/hypervideoR/blob/main/vignettes/recorded-replay.Rmd) | Follow original slots and their timing through a bounded sequence read. |

## Prerequisites

1. **Install a supported Cubert CUVIS SDK** from the [official releases](https://github.com/cubert-hyperspectral/cuvis.sdk/releases). The wrapper compiles against the 3.6.1 header. The vendor currently distributes Linux and Windows runtimes; macOS supports the stub installation only. Older SDK versions require separate qualification.
2. Set the `CUVIS_SDK` environment variable to the install directory
3. (Optional) Download sample data from [cloud.cubert-gmbh.de](https://cloud.cubert-gmbh.de/s/SrkSRja5FKGS2Tw)

## Installation

```r
# install.packages("pak")
pak::pak("CTTIR/cuvis.r")
```

For source installation, R >= 4.1 and a C compiler are required (Rtools on
Windows, command-line developer tools on macOS). Set `CUVIS_SDK` to the SDK
installation root before installation; both `cuvis.h` and a matching library
must be present. On Windows, also put the SDK's runtime `bin` directory on
`PATH` **before starting R** so Windows can resolve the DLL dependencies. Setting
an SDK variable alone does not establish a working runtime. For package
exploration without the SDK:

```sh
CUVIS_STUB=1 R CMD INSTALL .
Rscript -e 'library(cuvis.r); stopifnot(!cuvis_available())'
```

A stub cannot open, calibrate or export measurements. `cuvis_available()` checks
whether the SDK was linked; it does not establish runtime or calibration readiness.
For real measurements, also set `CUVIS_SETTINGS` to the directory containing the
correct factory/user calibration and provide a valid `.cu3s` recording.

Initialise once per R process. Repeated initialisation with the same settings is
safe while the SDK remains active. After `cuvis_shutdown()`, restart R before
using the SDK again; do not unload/reload the package to restart it. Run the
following examples in separate R sessions, or postpone shutdown until the whole
batch is finished.

Exports now require a new or empty directory by default. Use `overwrite = TRUE`
only to permit replacement deliberately. This changes the previous overwrite
behaviour. Successful export waits for the SDK flush and releases the exporter;
flush errors propagate to the caller. Directory paths longer than the SDK's 255-byte limit are rejected.
Use plain paths: SDK 3.6.1 lists special characters in export paths as a known
vendor limitation. Do not use the same output directory concurrently.

## Explicit processing and export

Use a recording with the required calibration references. This example
requests a new reconstruction and writes an ENVI export. Run it separately
from the stored read above.

```r
library(cuvis.r)

cuvis_init()

# Load a session file
session <- cuvis_session("path/to/measurement.cu3s")
print(session)

# Extract the data cube
mesu <- cuvis_get_measurement(session, 1)
ctx <- cuvis_processing_context(session)
cuvis_reprocess(ctx, mesu, mode = "raw")
cube <- cuvis_get_cube(mesu)
dim(cube)                        # [rows, cols, bands]
attr(cube, "wavelengths")        # wavelengths in nm

# Calibrate to reflectance
cuvis_reprocess(ctx, mesu, mode = "reflectance")
ref_cube <- cuvis_get_cube(mesu)

# Export to ENVI
cuvis_export_envi(mesu, "output/")

cuvis_shutdown()
```

## Single shots, scans and sequences

Initialise once in a fresh process. Pass the original recording explicitly.
The optional companion directory may be on another volume. It is indexed
without copying files or opening unrelated recordings.

```r
library(cuvis.r)
cuvis_init()
d <- cuvis_dataset("recording.cu3s", "companions")
d$info
table(d$assets$role)

m <- cuvis_get_measurement(d$session, 1L)
cuvis_get_metadata(m)
cuvis_channels(m)
if ("cube" %in% cuvis_channels(m)$key) {
  spectrum <- cuvis_get_cube(m, rows = 1, cols = 1)
  wavelength_nm <- cuvis_get_wavelengths(m)
}
dark <- cuvis_get_reference(d$session, "dark")
cuvis_walk(d$session, function(m, i) {
  if (is.null(m)) return(message("Dropped slot ", i))
  md <- cuvis_get_metadata(m)
  print(c(slot = i, sequence = md$session_info_sequence_no,
          time_ms = md$capture_time, flags = md$measurement_flags))
}, item_type = "all_frames")
cuvis_shutdown()
```

Indices are one-based in R. The SDK's sequence numbers and frame identifiers
are preserved separately. An absent nominal frame rate yields `NA`. Use the
original capture timestamps for elapsed time. The frame walk discards callback
results. Avoid keeping large arrays or handles between calls. A selection
reduces the R allocation, while the SDK can still decode an entire image.

Use `cuvis_read_channel(m, key)` for listed preview, pan, quality, sensor,
GPS or text data. Some recordings need explicit processing to produce a
cube. A standalone calibration spectrum may have only a calibration channel.
For recordings with more references than frames, prefer named reference
lookup because indexed access can fail in the SDK. Review the measurement
flags and the optional `cube_info_layer` before quantitative analysis.

SDK reflectance is stored as counts. Divide by 10000 once for fractional
reflectance and retain out-of-range values for quality review. Raw mode
returns a reconstructed cube without reference correction. A presentation
video has its own time base and cannot supply spectral measurements.

ENVI and TIFF exports select every band at unit gain. Session export retains
the processed cube when present and may require substantially more disk space.
Use a new directory per exported frame. The original recording remains the
source of session timing and reference identity.

## Read quality before interpreting spectra

A measurement warning applies to the frame. A `cube_info_layer` word covers
the whole spectrum at one pixel. Use a separate `pan_info_layer` for pan
data. These synthetic checks also work without the SDK.

```r
q <- matrix(c(0L, 24L, 128L, NA_integer_), nrow = 2L)
cuvis_decode_flags(80L)$flags$dark_temp
cuvis_quality(80L, q)$eligible
native <- cuvis_quality(80L, q, domain = "native")
native$frame_reasons
native$eligible
```

The default blocks the frame for dark and white temperature mismatches.
Only the zero word supports description of stored numbers under the explicit
native policy. The combined underflow flags in 24 exclude that spectrum.
Unknown bits and missing evidence leave support unresolved. Use only
`TRUE` positions and retain the warnings.

Processing can clear warnings and change values even within one mode.
Compare `before$measurement_flags` and `stored_quality` with the effective
`frame_flags` and `quality` from the same `cuvis_read_slot()` call.
Both checks must pass. Reference identity, calibration and units still
require separate verification.

A quality grid can have the correct dimensions and the wrong spatial order.
Verify the placement against independent evidence for the specific source.
`cuvis_read_slot()` preserves SDK order by default. When evidence supports
`quality_layout = "column_major"`, the reader maps stored quality on the
full grid before window selection. A reconstructed plane requires its own
evidence and separate `effective_quality_layout` choice. The original info
channel remains available in SDK order through `cuvis_read_channel()`.

## Recover a standalone sensor capture

For a standalone `.cu3` capture with an unavailable processing context,
`cuvis_read_snapshot()` can request reflectance from a matching factory
definition. Supply independently verified SHA-256 values for the capture,
factory, any TIFF fragments and the original linked dark and white files.
The reader checks device and calibration evidence and stages the definition
alone. It never installs replacement references. Compare the returned
`acquisition` with `references` and retain the original and resulting flags.
A recovered cube can still carry temperature or other calibration warnings.

## Inspect the original reference context

Use `cuvis_snapshot(path)` to read one standalone `.cu3` capture with its
original fragments. For a session, audit the original slot before requesting
a new reconstruction.

```r
if (cuvis_available() && !is.null(cuvis_sample_data("test_mesu.cu3s"))) {
  cuvis_init()
  session <- cuvis_sample_session()
  check <- cuvis_calibration_audit(session, slots = 1L, verify_content = TRUE)
  print(check$acquisition)
  print(check$references[c("type", "content_match", "quality_match",
                           "integration_match", "temperature_delta")])
  print(check$capabilities)
}
```

A positive SDK capability describes an available operation. Compare the
recorded reference to the explicit context copy before interpreting a
reconstruction. Check the original and resulting masks, sensor settings,
calibration identity and the independent acquisition record. Keep unknown
evidence unresolved. The audit never selects substitute references.

## Reconstruct with the session's references

Run this example in a fresh process after reviewing calibration evidence.
The session context loads the original references. An explicit assignment
with `cuvis_set_reference()` requires the full role name for an untyped
measurement. A typed reference keeps its recorded role. Use exact mode
names and retain acquisition evidence before changing any measurement.

```r
library(cuvis.r)
cuvis_init()
session <- cuvis_session("measurement.cu3s")
mesu <- cuvis_get_measurement(session, 1L, "all_frames")
stopifnot(!is.null(mesu))
ctx <- cuvis_processing_context(session, load_references = TRUE)
stopifnot(cuvis_has_reference(ctx, "dark"),
          cuvis_has_reference(ctx, "white"),
          cuvis_can_process(ctx, mesu, "reflectance"))
result <- cuvis_read_slot(session, 1L, rows = 1:4, cols = 1:4,
                         mode = "reflectance")
stopifnot(result$status == "ok", result$after$processing_mode == 2L)
result$before$measurement_flags
result$frame_flags
result$provenance$stored_quality_status
cuvis_quality(result$frame_flags, result$quality)$frame_reasons
cuvis_shutdown()
```

## API Reference

| Function | Description |
|----------|-------------|
| `cuvis_available()` | Check if the SDK is linked |
| `cuvis_init()` | Initialise the CUVIS SDK (once per R process) |
| `cuvis_is_initialized()` | Check if the SDK is initialised |
| `cuvis_version()` | SDK version |
| `cuvis_require_sdk()` | Require an approved build and optional library digest before opening a recording |
| `cuvis_shutdown()` | Release SDK resources |
| `cuvis_session(path)` | Load a `.cu3s` session file |
| `cuvis_session_count(session, item_type)` | Count measurements, frames or references |
| `cuvis_session_fps(session)` | Nominal frame rate of a session |
| `cuvis_slot_index(session)` | Retain original slot identity, gaps, times and channel shapes |
| `cuvis_read_slot(session, slot)` | Read a window and keep stored and effective quality separate |
| `cuvis_get_reference(session, type)` | Retrieve the recorded role directly |
| `cuvis_calibration_audit(session)` | Compare recorded and context references without changing them |
| `cuvis_can_process(ctx, mesu, mode)` | Ask the SDK about processing capability |
| `cuvis_snapshot(path)` | Open one standalone measurement or reference |
| `cuvis_read_snapshot(...)` | Request a reconstruction with independently pinned material |
| `cuvis_decode_flags(flags, scope)` | Decode frame, spectral or pan warning words |
| `cuvis_quality(frame_flags, quality)` | Evaluate support and retain unresolved evidence |
| `cuvis_get_measurement(session, i)` | Extract measurement by index |
| `cuvis_get_metadata(mesu)` | Get measurement metadata |
| `cuvis_processing_context(session)` | Create calibration context |
| `cuvis_set_reference(ctx, mesu, type)` | Set dark/white reference |
| `cuvis_has_reference(ctx, type)` | Check if a reference is set |
| `cuvis_reprocess(ctx, mesu, mode)` | Reprocess to target level |
| `cuvis_get_cube(mesu)` | Extract 3D data array |
| `cuvis_get_wavelengths(mesu)` | Get wavelength vector |
| `cuvis_export_envi(mesu, dir)` | Export to ENVI format |
| `cuvis_export_tiff(mesu, dir)` | Export to TIFF format |
| `cuvis_export_session(mesu, dir)` | Export to .cu3s format |
| `cuvis_sample_data(file)` | Locate vendor sample data |
| `cuvis_sample_session()` | Load the default sample session |
| `cuvis_processing_modes`, `cuvis_reference_types` | SDK enumeration values |

## Integration with hyperspectR

cuvis.r is designed as the I/O backend for [hyperspectR](https://github.com/CTTIR/hyperspectR):

```r
library(hyperspectR)

# hyperspectR uses cuvis.r internally for .cu3s files
cube <- hs_read_cubert("measurement.cu3s")
```

## Developer validation

```sh
python3 tools/test-configure.py
python3 tools/test-native.py /path/to/vendor/cuvis.h
CUVIS_STUB=1 R CMD build .
CUVIS_STUB=1 R CMD check --as-cran cuvis.r_0.3.0.tar.gz
```

The native fixture checks memory layout, malformed buffers, lifecycle and export
arguments with synthetic SDK responses. It does not validate vendor calibration,
real files, runtime linking, or camera operation. See `MAINTENANCE.md` for the
release gates and observed evidence.

## Licence

Apache License 2.0

## Citation

If you use this software, please cite it as:

> R. Heller (2026). *cuvis.r: R bindings for the Cubert CUVIS hyperspectral SDK* [Computer software]. https://github.com/CTTIR/cuvis.r

The Zenodo metadata is a draft; no published DOI is claimed.


## Use of LLM tools

Where applicable, LLM tools were used for narrowly defined, non-authorial tasks:
copyediting, prose refinement, Markdown/LaTeX formatting, boilerplate scaffolding
(such as CI configurations and build scripts), and code refactoring. Tools included
[Chat AI](https://kisski.gwdg.de/leistungen/2-02-llm-service/), the KISSKI
(GWDG) service, and self-hosted **Mistral Small (24B, Apache-2.0)** served through
a local **vLLM architecture** on an Ubuntu Linux workstation with Intel
processors and NVIDIA GPUs. Self-hosted use also includes models that were
further trained (fine-tuned) or weight-edited in-house for specific tasks.
All self-hosted models ran locally, with no data sent to third parties.

All scientific claims, methodological choices, analyses, interpretations and
conclusions remain the authors' own. Where applicable, LLM-generated material
must be reviewed and revised before inclusion, and references must be verified
against their DOI, arXiv ID or ISBN.

Local software setup: vLLM with Python/PyTorch, plus R and RStudio.

## Branding

Editable R sources and regeneration instructions are in
[tools/branding](https://github.com/CTTIR/cuvis.r/tree/main/tools/branding).
