# Calibration Workflow with cuvis.r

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

Use this workflow when a new reconstruction is justified. First inspect
the stored mode, original slot and quality as shown in the [recording
guide](https://github.com/CTTIR/cuvis.r/blob/main/vignettes/cuvis-r-intro.Rmd).
The following commands require your own recording, matching references
and a linked SDK. They are shown without running the vendor pipeline.

## Overview

This vignette demonstrates the full calibration pipeline for Cubert
hyperspectral data: loading raw measurements, setting dark and white
references, and reprocessing to calibrated reflectance.

## Calibration Pipeline

Cubert cameras capture raw sensor data that must be calibrated through
several stages:

1.  **Raw** – unprocessed sensor readout
2.  **Dark subtract** – dark current noise removed
3.  **Spectral radiance** – calibrated to physical units (W/m^2/sr/nm)
4.  **Reflectance** – normalised by a white reference. Preserve
    excursions outside the nominal range for review.

## Step-by-Step Workflow

### 1. Initialise and Load Data

``` r

library(cuvis.r)

cuvis_init()

# Load the measurement session
session <- cuvis_session("path/to/measurement.cu3s")
mesu <- cuvis_get_measurement(session, 1)
```

### 2. Create Processing Context

The processing context holds calibration state and is created from the
session file. If the session already contains embedded references, they
are loaded automatically:

``` r

ctx <- cuvis_processing_context(session, load_references = TRUE)

# Check which references were loaded
cuvis_has_reference(ctx, "dark")
cuvis_has_reference(ctx, "white")
```

### 3. Set References (if needed)

If the session does not contain embedded references, load them from
separate files:

``` r

# Load dark reference
dark_session <- cuvis_session("path/to/dark.cu3s")
dark_mesu <- cuvis_get_measurement(dark_session, 1)
cuvis_set_reference(ctx, dark_mesu, "dark")

# Load white reference
white_session <- cuvis_session("path/to/white.cu3s")
white_mesu <- cuvis_get_measurement(white_session, 1)
cuvis_set_reference(ctx, white_mesu, "white")
```

### 4. Reprocess to Reflectance

``` r

cuvis_reprocess(ctx, mesu, mode = "reflectance")

# Extract the calibrated cube
cube <- cuvis_get_cube(mesu)
dim(cube)

# SDK reflectance uses 10000 counts per unit. Retain values above one.
fraction <- cube / 10000
range(fraction, na.rm = TRUE)
```

### 5. Compare Processing Levels

``` r

# Get raw data first
mesu_raw <- cuvis_get_measurement(session, 1)
cuvis_reprocess(ctx, mesu_raw, mode = "raw")
cube_raw <- cuvis_get_cube(mesu_raw)

# Compare a single pixel spectrum
pixel_raw <- cube_raw[50, 50, ]
pixel_ref <- fraction[50, 50, ]
wavelengths <- attr(cube, "wavelengths")

# Raw counts and reflectance have different units, so each gets its own
# panel and axis instead of two curves sharing one plot
op <- par(mfrow = c(1, 2), mar = c(4.5, 4.5, 2.5, 1))
plot(wavelengths, pixel_raw, type = "l", lwd = 2, col = "#D55E00",
     xlab = "Wavelength (nm)", ylab = "Raw signal (counts)",
     main = "Raw")
plot(wavelengths, pixel_ref, type = "l", lwd = 2, col = "#0072B2",
     xlab = "Wavelength (nm)", ylab = "Reflectance fraction",
     main = "Reflectance")
par(op)
```

### 6. Export Calibrated Data

``` r

# Export as ENVI (compatible with terra, stars, hsdar, etc.)
cuvis_export_envi(mesu, "output/calibrated/")

# Export as multi-channel TIFF
cuvis_export_tiff(mesu, "output/tiff/",
                  format = "MultiChannel", compression = "LZW")
```

### 7. Shutdown

``` r

cuvis_shutdown()
```

## Integration with hyperspectR

If you have the [hyperspectR](https://github.com/CTTIR/hyperspectR)
package installed, it uses cuvis.r as a backend:

``` r

library(hyperspectR)

# Reads .cu3s files using cuvis.r internally
cube <- hs_read_cubert("measurement.cu3s")

# Full hyperspectR analysis pipeline
hs_plot_clinical(cube)
```
