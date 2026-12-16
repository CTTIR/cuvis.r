# Getting Started with cuvis.r

![cuvis.r logo](figures/logo.svg)![cuvis.r logo](figures/logo-dark.svg)

[![R-CMD-check](https://github.com/CTTIR/cuvis.r/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/CTTIR/cuvis.r/actions/workflows/R-CMD-check.yaml)
[![pkgdown](https://github.com/CTTIR/cuvis.r/actions/workflows/pkgdown.yaml/badge.svg)](https://cttir.github.io/cuvis.r/)
[![Codecov test
coverage](https://codecov.io/gh/CTTIR/cuvis.r/branch/main/graph/badge.svg)](https://app.codecov.io/gh/CTTIR/cuvis.r?branch=main)
[![License: Apache
2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)
[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)

**CTTIR · Hyperspectral imaging** ·
[cuvis.r](https://github.com/CTTIR/cuvis.r) ·
[Suite](https://github.com/CTTIR/hyperloom)

Start with the stored measurement. Check its slot, available channels
and quality before deciding whether another reconstruction is
appropriate.

``` r

cuvis.r::cuvis_available()
#> [1] FALSE
```

The availability and synthetic quality checks run with a linked SDK or a
stub build. Session examples require the SDK and your own recording.

## Overview

**cuvis.r** provides R bindings to the Cubert CUVIS C SDK for reading,
processing, and exporting hyperspectral imaging data from Cubert
snapshot cameras. It mirrors the API of
[cuvis.python](https://github.com/cubert-hyperspectral/cuvis.python).

## Prerequisites

1.  Install the **Cubert CUVIS SDK** for a supported Linux or Windows
    platform from
    <https://github.com/cubert-hyperspectral/cuvis.sdk/releases>
2.  Set the `CUVIS_SDK` environment variable to the SDK install
    directory
3.  Install cuvis.r from GitHub:

``` r

# install.packages("pak")
pak::pak("CTTIR/cuvis.r")
```

## Quick Start

The SDK may be initialised only once per R process. Keep it active for
the whole batch, then shut down once. Restart R before another batch
after shutdown. macOS supports stub installation, not the vendor
runtime. Exports require a new or empty directory unless
`overwrite = TRUE` is explicitly requested.

### Initialise the SDK

Every cuvis.r session begins with
[`cuvis_init()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_init.md)
and ends with
[`cuvis_shutdown()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_shutdown.md):

``` r

library(cuvis.r)

cuvis_init()
```

### Load a Session File

Cubert cameras store measurements in `.cu3s` session files. Load one
with
[`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md):

``` r

session <- cuvis_session("path/to/measurement.cu3s")
print(session)
```

### Inspect a physical slot

An original slot can be missing. Select it before filtering gaps, and
keep capture time separate from the SDK frame identifier. A single-pixel
window lets you inspect the stored spectrum without an R copy of the
full cube.

``` r

index <- cuvis_slot_index(session, slots = 1L)
index[c("slot", "status", "capture_time_ms", "frame_flags")]
index$channels[[1]]
if (index$status == "ok") {
  tile <- cuvis_read_slot(session, 1L, rows = 1L, cols = 1L)
  if (tile$status == "ok") {
    tile$wavelengths
    tile$quality
  }
}
```

An unavailable cube may still have other image or calibration channels.
The SDK may decode a full image internally even for a small request.

### Keep original and effective quality separate

A frame word and a local image word have different dictionaries. Decode
`cube_info_layer` words at their original spatial positions. A single
known local warning affects the entire spectrum. Keep pan flags on the
pan grid. This example uses synthetic words only.

``` r

quality <- matrix(c(0L, 24L, 128L, NA_integer_), 2L)
d <- cuvis.r::cuvis_decode_flags(quality, "cube")
d$dictionary[c("bit", "reason")]
#>   bit                         reason
#> 1   1                overilluminated
#> 2   2                      bad_pixel
#> 3   4      overilluminated_reference
#> 4   8 underflow_measurement_min_dark
#> 5  16       underflow_white_min_dark
#> 6  32        reference_calc_overflow
#> 7  64                     incomplete
d$unknown_bits
#>      [,1] [,2]
#> [1,]    0  128
#> [2,]    0   NA
strict <- cuvis.r::cuvis_quality(80L, quality)
native <- cuvis.r::cuvis_quality(80L, quality, domain = "native")
native$frame_reasons
#> [1] "dark_temp"  "white_temp"
strict$eligible
#>       [,1]  [,2]
#> [1,] FALSE FALSE
#> [2,] FALSE FALSE
native$eligible
#>       [,1] [,2]
#> [1,]  TRUE   NA
#> [2,] FALSE   NA
```

Frame 80 reports both dark and white temperature mismatches. Under the
native policy only a known clean pixel supports description of stored
spectral numbers here. Word 24 carries both underflow warnings. Word 128
has an unknown bit. Missing evidence stays unresolved unless a known
exclusion applies. Keep all reasons and use only entries equal to
`TRUE`.

A new reconstruction can clear both frame and pixel warnings while
changing the values. For recordings with a stored cube, check both sets
of flags on a verified common grid. The reader keeps the selected
original pixel words before invoking the SDK.

``` r

result <- cuvis_read_slot(session, 1L, rows = 1:4, cols = 1:4,
                         mode = "reflectance")
stopifnot(result$status == "ok", result$provenance$stored_quality_available,
          !is.null(result$quality))
original <- cuvis_quality(result$before$measurement_flags, result$stored_quality)
effective <- cuvis_quality(result$frame_flags, result$quality)
joint <- original$eligible & effective$eligible
which(joint, arr.ind = TRUE)
```

These flags alone cannot establish reference identity, calibrated units
or physiological validity. Check the sensor geometry and calibration
records before comparing the measurements.

### Extract a Measurement

Session files contain one or more measurements. Access them by index
(1-based):

``` r

mesu <- cuvis_get_measurement(session, 1)
print(mesu)
```

### Inspect Metadata

``` r

md <- cuvis_get_metadata(mesu)
md$name
md$integration_time
md$serial_number
md$product_name
```

### Request a raw reconstruction

The hyperspectral data cube is returned as a 3D R array
`[rows, cols, bands]` with wavelength metadata attached:

``` r

# First, process to generate the cube
ctx <- cuvis_processing_context(session)
cuvis_reprocess(ctx, mesu, mode = "raw")

cube <- cuvis_get_cube(mesu)
dim(cube)                        # e.g., c(100, 100, 61)
attr(cube, "wavelengths")        # wavelengths in nm
```

You can subset bands, compute means, or use standard R array operations:

``` r

# Mean value per band: the spectrum averaged over the whole image
band_means <- apply(cube, 3, mean, na.rm = TRUE)

# Extract a single band (e.g., band 30)
band <- 30
single_band <- cube[, , band]

# Show it as an image. The cube is indexed [row, col, band] and row 1 is the
# first image line, whereas image() draws the first index of a matrix along
# the x axis, starting at the bottom. Transpose the band and reverse the row
# axis so the picture is not rotated or mirrored; asp = 1 keeps pixels square.
# Yellow marks high values, dark purple low values (viridis).
image(
  x = seq_len(ncol(single_band)), y = seq_len(nrow(single_band)),
  z = t(single_band),
  ylim = c(nrow(single_band) + 0.5, 0.5), asp = 1,
  col = hcl.colors(64, "viridis"),
  axes = FALSE, xlab = "", ylab = "",
  main = sprintf("Band %d (%.0f nm)", band, attr(cube, "wavelengths")[band])
)
```

### Export to Standard Formats

``` r

# ENVI format (widely supported by remote sensing tools)
cuvis_export_envi(mesu, "output/envi/")

# Multi-channel TIFF
cuvis_export_tiff(mesu, "output/tiff/")
```

### Shutdown

``` r

cuvis_shutdown()
```

## Next Steps

- See
  [`vignette("cuvis-r-calibration")`](https://cttir.github.io/cuvis.r/dev/articles/cuvis-r-calibration.md)
  for the full calibration workflow (dark/white references, reflectance
  conversion)
- See the [cuvis.python
  examples](https://github.com/cubert-hyperspectral/cuvis.python.examples)
  for workflow patterns that translate directly to cuvis.r
