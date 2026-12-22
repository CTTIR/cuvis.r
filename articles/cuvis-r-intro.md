# Getting Started with cuvis.r

Package maintainer R. Heller ([ORCID
0000-0001-8006-9742](https://orcid.org/0000-0001-8006-9742))

![cuvis.r logo](figures/logo.svg)![cuvis.r logo](figures/logo-dark.svg)

The Zenodo DOI `10.5281/zenodo.21889930` is reserved for `cuvis.r` and
will resolve after publication.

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

Assess the slot, available channels and quality of the stored
measurement before deciding whether another reconstruction is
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

## Example 1. Which spectra can describe a region?

This synthetic 8 × 12 grid has three bands, nine underflow warnings, two
saturated pixels and two unresolved words. The unusually high patch
tests how much the exclusions change a mean. Keep the numbers and the
status grid separate so the original counts remain available for
inspection.

``` r

library(cuvis.r)
#> Note: Cubert CUVIS SDK not detected. Install from https://github.com/cubert-hyperspectral/cuvis.sdk/releases and set the CUVIS_SDK environment variable.
signal <- outer(1:8, 1:12, function(row, col) 300 + 14 * row + 9 * col)
counts <- array(c(signal, 2 * signal, 3 * signal), c(8, 12, 3))
counts[2:4, 8:10, ] <- 3000
q <- matrix(0L, 8, 12)
q[2:4, 8:10] <- 16L
q[6, 3:4] <- 1L
q[7, 9] <- 128L
q[7, 10] <- NA_integer_
check <- cuvis_quality(0L, q, domain = "native")
keep <- !is.na(check$eligible) & check$eligible
stopifnot(sum(keep) == 83, sum(is.na(check$eligible)) == 2)
data.frame(
  band = 1:3,
  all_96 = apply(counts, 3, mean),
  supported_83 = apply(counts, 3, function(b) mean(b[keep]))
)
#>   band    all_96 supported_83
#> 1    1  663.0938     419.9880
#> 2    2 1044.9375     839.9759
#> 3    3 1426.7812    1259.9639
```

``` r

state <- ifelse(is.na(check$eligible), 3L, ifelse(keep, 1L, 2L))
status_colours <- c("#00796b", "#a93421", "#e7ae42")
op <- par(mfrow = c(1, 2), mar = c(4, 2, 2.4, 0.6), cex = 0.84)
panel <- function(z, palette, title) {
  image(1:12, 1:8, t(z), ylim = c(8.5, 0.5), asp = 1,
        col = palette, xlab = "", ylab = "", main = title, yaxt = "n")
  axis(2, at = c(1, 3, 5, 8), las = 1)
}
panel(counts[, , 2], hcl.colors(64, "viridis"), "Band 2 in stored counts")
mtext("Dark to light, 646 to 3,000 counts", side = 1, line = 2.4)
panel(state, status_colours, "Whole-spectrum support")
legend("bottom", inset = c(0, -0.28), xpd = NA, horiz = TRUE,
       legend = c("Use", "Exclude", "Unknown"), fill = status_colours,
       bty = "n", cex = 0.85)
```

![A bright rectangular patch at upper right has underflow flags. Two
lower pixels are excluded and two others have unresolved
quality.](cuvis-r-intro_files/figure-html/region-map-1.png)

``` r

par(op)
```

The mean drops in all three bands. Removing the bright patch alone would
miss the two saturated pixels in row 6. Only a separate, verified
quality plane can establish which positions are flagged. The reader
preserves SDK order by default. Use `quality_layout = "column_major"`
only with independent evidence for that specific recording and plane. A
cropped matrix cannot determine the full-grid reindexing.

## Example 2. Can two time points be connected?

The synthetic recording in this example contains a dropped slot and one
clock reversal. The two temperature warnings permit descriptive native
reads where local words are clean. The stricter policy excludes those
same frames. Retain the physical positions and elapsed milliseconds so a
reader can see both gaps.

``` r

frames <- data.frame(
  slot = 1:8,
  ms = c(0, 38, 82, NA, 165, 211, 202, 249),
  frame_word = c(0, 0, 80, NA, 0, 80, 0, 0),
  centre = c(320, 365, 345, NA, 380, 420, 395, 460)
)
support <- function(domain) {
  vapply(frames$frame_word, function(word) {
    if (is.na(word)) return(NA)
    cuvis_quality(word, matrix(0L), domain)$eligible[1]
  }, logical(1))
}
frames$native <- support("native")
frames$strict <- support("reflectance")
left <- head(frames$slot, -1)
right <- left + 1L
join <- which(frames$native[left] & frames$native[right] &
                diff(frames$ms) > 0)
stopifnot(identical(join, c(1L, 2L, 5L, 7L)))
frames
#>   slot  ms frame_word centre native strict
#> 1    1   0          0    320   TRUE   TRUE
#> 2    2  38          0    365   TRUE   TRUE
#> 3    3  82         80    345   TRUE  FALSE
#> 4    4  NA         NA     NA     NA     NA
#> 5    5 165          0    380   TRUE   TRUE
#> 6    6 211         80    420   TRUE  FALSE
#> 7    7 202          0    395   TRUE   TRUE
#> 8    8 249          0    460   TRUE   TRUE
```

``` r

op <- par(mar = c(4.2, 4.5, 2, 1))
with(frames, {
  plot(ms, centre, type = "n", xlab = "Elapsed time (ms)",
       ylab = "Centre pixel (counts)", ylim = c(305, 492), las = 1)
  segments(ms[join], centre[join], ms[join + 1], centre[join + 1],
           col = "#173451", lwd = 2)
  points(ms, centre, pch = ifelse(strict, 16, 17), cex = 1.3,
         col = ifelse(strict, "#00796b", "#b94c14"))
  text(ms, centre, labels = slot, pos = ifelse(slot == 7, 1, 3), cex = 0.85)
  legend("topleft", c("Clear words", "Native only"), pch = c(16, 17),
         col = c("#00796b", "#b94c14"), bty = "n")
})
```

![Seven points form three separate segments. Slot 4 is missing and time
reverses from slot 6 to 7. Orange triangles mark two temperature
warnings.](cuvis-r-intro_files/figure-html/timing-plot-1.png)

``` r

par(op)
```

Slots 6 and 7 change order on the clock axis. Preserve their original
indices and investigate timing before estimating rates. Neither a
nominal frame rate nor interpolation establishes the missing
observation. For recorded analysis see the [hypervideoR replay
guide](https://github.com/CTTIR/hypervideoR/blob/main/vignettes/recorded-replay.Rmd).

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
[`cuvis_init()`](https://cttir.github.io/cuvis.r/reference/cuvis_init.md)
and ends with
[`cuvis_shutdown()`](https://cttir.github.io/cuvis.r/reference/cuvis_shutdown.md):

``` r

library(cuvis.r)

cuvis_init()
```

### Verify the reconstruction environment

The installation path alone does not identify the build loaded by R. For
a repeat measurement, compare the running SDK with the exact build
recorded in a separate protocol. Include the approved library SHA-256 on
Linux for an independent binary check. Keep settings, factory
definitions and original reference files with the protocol.

``` r

protocol <- readRDS("approved-sdk.rds")
runtime <- cuvis_require_sdk(protocol$version, protocol$sha256)
```

When a version changes, reconstruct identical pinned inputs separately.
Compare the original and processed flag words as well as native values.
A pixel with zero flags on both builds can still have different values.

### Load a Session File

Cubert cameras store measurements in `.cu3s` session files. Load one
with
[`cuvis_session()`](https://cttir.github.io/cuvis.r/reference/cuvis_session.md):

``` r

session <- cuvis_session("path/to/measurement.cu3s")
print(session)
```

### Inspect a physical slot

An original slot can be missing. Select it before filtering gaps, and
keep capture time separate from the SDK frame identifier. With a
single-pixel window, the stored spectrum can be examined without copying
the entire cube into R.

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

Frame word 80 reports both dark and white temperature mismatches. Under
the native policy only a known clean pixel supports description of
stored spectral numbers here. Word 24 carries both underflow warnings.
Word 128 has an unknown bit. Missing evidence stays unresolved unless a
known exclusion applies. Keep all reasons and use only entries equal to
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

If a recorded cube exists, the original and effective grids must have
independent alignment evidence. Set `effective_quality_layout`
separately when needed. A source containing only sensor data has no
original spectral quality plane. Keep this absence explicit.

These flags alone cannot establish reference identity, calibrated units
or physiological validity. Check the sensor geometry and calibration
records before comparing the measurements.

### Extract a Measurement

Session files contain one or more measurements. Access them by index
(1-based):

``` r

mesu <- cuvis_get_measurement(session, 1L, "all_frames")
stopifnot(!is.null(mesu))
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

ctx <- cuvis_processing_context(session)
stopifnot(cuvis_can_process(ctx, mesu, "raw"))
cuvis_reprocess(ctx, mesu, mode = "raw")

cube <- cuvis_get_cube(mesu)
dim(cube)                        # e.g., c(100, 100, 61)
attr(cube, "wavelengths")        # wavelengths in nm
```

Bands can be selected, means calculated and standard R array operations
applied:

``` r

# Unfiltered diagnostic, including all flagged values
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
  [`vignette("cuvis-r-calibration")`](https://cttir.github.io/cuvis.r/articles/cuvis-r-calibration.md)
  for the full calibration workflow (dark/white references, reflectance
  conversion)
- See the [cuvis.python
  examples](https://github.com/cubert-hyperspectral/cuvis.python.examples)
  for workflow patterns that translate directly to cuvis.r

## Repeat a window across a recording

Use physical slot numbers when aligning camera captures with events. A
reader holds the embedded references for one mode and session. A gap
returns a status and no values. Review the frame flags and both quality
planes before analysing a reconstructed signal.

``` r

reader <- cuvis_slot_reader(session, mode = "reflectance")
index <- cuvis_slot_index(session)
observed <- head(index$slot[index$status == "ok"], 3L)
extract <- function(i) reader(i, rows = 1:4, cols = 2:6)
windows <- lapply(observed, extract)
vapply(windows, function(x) x$status, character(1))
```
