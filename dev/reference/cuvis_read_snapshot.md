# Reconstruct a pinned standalone sensor capture with its own factory

Explicit opt-in for a sensor-only `.cu3` measurement with original dark
and white links. Only the supplied factory definition is staged in a
temporary directory. The SDK must report identical calibration IDs for
the source, factory and context. This route never assigns substitute
references. A successful reconstruction does not validate calibration.

## Usage

``` r
cuvis_read_snapshot(
  path,
  factory,
  source_sha256,
  factory_sha256,
  reference_sha256,
  companion_sha256 = NULL,
  role = "measurement",
  mode = "reflectance",
  rows = NULL,
  cols = NULL,
  bands = NULL
)
```

## Arguments

- path:

  Local `.cu3` measurement. Keep all original TIFF fragments.

- factory:

  Local `.daq` or `.xml` factory definition.

- source_sha256, factory_sha256:

  Independent expected SHA-256 strings.

- reference_sha256:

  Named character vector of file hashes for `dark` and `white`. The
  reader uses only the original SDK links.

- companion_sha256:

  Named hashes of adjacent TIFF fragments, with suffixes such as
  `"_PANIMAGE.tiff"`. Use NULL if none exist.

- role:

  Source role. This workflow only accepts "measurement".

- mode:

  Only "reflectance" is supported by this workflow.

- rows, cols, bands:

  Optional one-based image indices as in
  [`cuvis_get_cube()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_get_cube.md).

## Value

A list with selected `values`, `wavelengths`, `quality` in SDK order,
`frame_flags`, `before` and `after` metadata, `references`,
`acquisition`, `selection`, `channels` and `provenance`. Metadata may
identify a source. Original and effective flags remain separate.
Provenance records hashes, explicit context reference masks before and
after processing and the unverified effective reference and calibration
status. The SDK may use intrinsic references without exposing an
internal calculation trace.

## See also

[`cuvis_snapshot()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_snapshot.md),
[`cuvis_calibration_audit()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_calibration_audit.md),
[`cuvis_quality()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_quality.md)

## Examples

``` r
if (FALSE) { # \dontrun{
cuvis_init()
pins <- readRDS("verified-hashes.rds")
x <- cuvis_read_snapshot(
  "measurement.cu3", "factory.daq",
  source_sha256 = pins$source, factory_sha256 = pins$factory,
  reference_sha256 = c(dark = pins$dark, white = pins$white),
  companion_sha256 = c("_PANIMAGE.tiff" = pins$pan),
  rows = 1:5, cols = 1:6
)
x$references
x$before$measurement_flags
cuvis_quality(x$frame_flags, x$quality)$frame_reasons
cuvis_shutdown()
} # }
```
