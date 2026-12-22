# Calibration Workflow with cuvis.r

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

First, distinguish the original acquisition from the reconstructed
image. Two synthetic examples run with any installation, including the
stub. The linked workflow at the end uses your own recording. For a
first inspection of channels, frame gaps and spatial order see the
[recording
guide](https://github.com/CTTIR/cuvis.r/blob/main/vignettes/cuvis-r-intro.Rmd).

## Example 1. When does a white reference fail?

Consider a synthetic sample and a white target recorded with the same
exposure and a linear detector. For this demonstration, the white target
defines one unit. Divide the dark-corrected sample by the dark-corrected
white. A zero or negative denominator cannot support this estimate. A
very small positive denominator also deserves scrutiny because it
amplifies measurement error.

``` r

library(cuvis.r)
#> Note: Cubert CUVIS SDK not detected. Install from https://github.com/cubert-hyperspectral/cuvis.sdk/releases and set the CUVIS_SDK environment variable.
nm <- seq(500, 640, by = 20)
dark <- rep(100, length(nm))
white <- dark + c(400, 460, 420, 0, 320, 4, 280, 300)
sample_counts <- dark + c(120, 161, 168, 45, 160, 2, 315, 135)
span <- white - dark
ok <- span > 0
ratio <- change <- rep(NA_real_, length(nm))
ratio[ok] <- (sample_counts[ok] - dark[ok]) / span[ok]
change[ok] <- 1 / span[ok]
stopifnot(is.na(ratio[4]), change[6] == 0.25, ratio[7] > 1)
data.frame(nm, span, ratio, one_count_change = round(change, 4))
#>    nm span ratio one_count_change
#> 1 500  400 0.300           0.0025
#> 2 520  460 0.350           0.0022
#> 3 540  420 0.400           0.0024
#> 4 560    0    NA               NA
#> 5 580  320 0.500           0.0031
#> 6 600    4 0.500           0.2500
#> 7 620  280 1.125           0.0036
#> 8 640  300 0.450           0.0033
```

``` r

op <- par(mfrow = c(1, 2), mar = c(4, 4.2, 2.4, 0.8), cex = 0.87)
plot(nm, ratio, type = "b", pch = 16, col = "#1565c0", ylim = c(0, 1.25),
     xlab = "Wavelength (nm)", ylab = "Sample / white", las = 1,
     main = "Dark-corrected ratio")
abline(h = 1, col = "#173451", lty = 2)
text(nm[4], 0.16, "No span", cex = 0.85)
plot(nm, change, type = "h", lwd = 4, col = "#00796b", ylim = c(0, 0.28),
     xlab = "Wavelength (nm)", ylab = "Change in ratio", las = 1,
     main = "Effect of one extra count")
points(nm, change, pch = 16, col = "#00796b")
```

![The illustrative ratio has a missing point at 560 nm and exceeds one
at 620 nm. A one-count perturbation changes the ratio most at 600
nm.](cuvis-r-calibration_files/figure-html/ratio-plot-1.png)

``` r

par(op)
```

A one-count change at 600 nm shifts the result by 0.25, compared with
0.0025 at 500 nm. The spike at 620 nm stays above one for review. These
are sensitivity calculations, with no universal acceptance threshold.
The SDK may use separate white-dark references or other instrument
corrections. The simple ratio cannot reproduce those steps or establish
a calibration uncertainty.

## Example 2. What changes after processing?

Assume that two 3 × 4 quality planes have verified alignment. The
reconstruction clears two warnings and introduces another. One original
word is unknown. A separate frame-level check tests a reconstruction
that also clears a poor-reference warning.

``` r

q0 <- matrix(c(0, 0, 16, 0, 0, 24, 0, 0, 0, 0, 128, 0), 3, byrow = TRUE)
q1 <- matrix(0L, 3, 4)
q1[3, 1] <- 2L
before <- cuvis_quality(0L, q0)
after <- cuvis_quality(0L, q1)
joint <- before$eligible & after$eligible
count <- function(x) {
  c(clear = sum(x, na.rm = TRUE), excluded = sum(!x, na.rm = TRUE),
    unknown = sum(is.na(x)))
}
audit <- rbind(Original = count(before$eligible),
               Effective = count(after$eligible), Joint = count(joint))
poor <- cuvis_quality(2L, q0)
stopifnot(audit["Joint", "clear"] == 8,
          !any(poor$eligible & after$eligible))
poor$frame_reasons
#> [1] "poor_reference"
audit
#>           clear excluded unknown
#> Original      9        2       1
#> Effective    11        1       0
#> Joint         8        3       1
```

``` r

op <- par(mar = c(4, 6, 3.2, 0.7))
colours <- c("#00796b", "#a93421", "#e7ae42")
barplot(t(audit[3:1, ]), horiz = TRUE, las = 1, col = colours,
        xlab = "Number of positions", xlim = c(0, 12), border = NA)
legend("top", inset = c(0, -0.3), xpd = NA, horiz = TRUE,
       legend = colnames(audit), fill = colours, bty = "n")
```

![The original plane has nine clear positions, the effective plane
eleven and their intersection eight. One remains unknown in the
intersection.](cuvis-r-calibration_files/figure-html/support-plot-1.png)

``` r

par(op)
```

Eight positions pass both pixel checks when the original frame word is
zero. With frame word 2, the poor-reference flag excludes every position
under the strict policy. Neither outcome proves that a ratio is
calibrated. Preserve the original frame and local evidence even if every
effective word becomes zero.

## Linked workflow for a session

These commands are shown for an SDK installation with local data.
Initialise once per R process. The SDK’s raw mode reconstructs a
spectral cube from sensor data. Dark subtraction, reflectance and
spectral radiance are separate processing choices with different
prerequisites. The SDK specifies radiance in W m⁻² sr⁻¹ µm⁻¹.
Reflectance uses 10,000 counts per unit fraction.

### Inspect the acquisition, references and processing modes

``` r

library(cuvis.r)
cuvis_init()
session <- cuvis_session("path/to/measurement.cu3s")
a <- cuvis_calibration_audit(session, slots = 1L, verify_content = TRUE)
stopifnot(a$acquisition$status == "ok")
a$acquisition[c("mode", "frame_flags", "temperature", "integration_time_ms")]
a$references[c("type", "linked", "same_device", "same_calibration",
               "integration_match", "temperature_delta", "content_match",
               "quality_match", "reference_flags", "context_flags")]
a$capabilities
```

The recorded reference and the copy in the processing context may
differ. Check identity, quality, exposure, temperature, response and the
target protocol. A positive capability response indicates only that the
SDK can attempt the operation. Missing values require investigation.

### Select the reference context deliberately

``` r

m <- cuvis_get_measurement(session, 1L, "all_frames")
ctx <- cuvis_processing_context(session, load_references = TRUE)
stopifnot(cuvis_has_reference(ctx, "dark"),
          cuvis_has_reference(ctx, "white"),
          cuvis_can_process(ctx, m, "reflectance"))
```

If explicit assignment is required for a separate experiment, use a
fresh context and the verified roles. This example keeps the session’s
own dark and white. Some devices also require other references. An
untyped file needs an explicit role, and a recorded role cannot be
silently changed. Do not select a different recording by filename alone.

``` r

trial <- cuvis_processing_context(session, load_references = FALSE)
for (role in c("dark", "white")) {
  reference <- cuvis_get_reference(session, role)
  stopifnot(!is.null(reference))
  cuvis_set_reference(trial, reference, role)
}
cuvis_can_process(trial, m, "reflectance")
```

### Compare a stored and a reconstructed spectrum

The slot reader creates a fresh measurement and a session context. It
does not use the separate trial context. Confirm spatial alignment for
both planes before pairing positions. If there is no stored spectral
cube, retain that absence and inspect the effective evidence separately.

``` r

original <- cuvis_read_slot(session, 1L, rows = 1L, cols = 1L)
result <- cuvis_read_slot(session, 1L, rows = 1L, cols = 1L,
                          mode = "reflectance")
stopifnot(result$status == "ok", result$after$processing_mode == 2L)
result$provenance$stored_quality_status
result$before$measurement_flags
result$frame_flags
if (original$status == "ok") {
  stopifnot(identical(original$quality, result$stored_quality),
            identical(original$wavelengths, result$wavelengths))
  data.frame(nm = result$wavelengths,
             stored = as.vector(original$values),
             reconstructed_fraction = as.vector(result$values) / 10000)
}
```

### Export an explicitly requested reconstruction

The low-level function changes its measurement in place. Keep your
original recording and a separate audit record of both quality checks.
Use new export directories and verify the exported geometry and units.

``` r

cuvis_reprocess(ctx, m, mode = "reflectance")
stopifnot(cuvis_get_metadata(m)$processing_mode == 2L)
cuvis_export_envi(m, "output/envi/")
cuvis_export_tiff(m, "output/tiff/", format = "MultiChannel", compression = "LZW")
cuvis_shutdown()
```

For a standalone `.cu3` inspect the source with
[`cuvis_snapshot()`](https://cttir.github.io/cuvis.r/reference/cuvis_snapshot.md)
first. A sensor-only capture with original links and a matching factory
may qualify for the guarded
[`cuvis_read_snapshot()`](https://cttir.github.io/cuvis.r/reference/cuvis_read_snapshot.md)
route. Obtain reviewed SHA-256 digests for every required file
independently. The route retains temperature warnings and leaves
calibration unverified. For downstream work, consult the [hyperspectR
guides](https://github.com/CTTIR/hyperspectR) and carry evidence of
units, coordinates and support into every conversion.
