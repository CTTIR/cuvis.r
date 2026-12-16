# Ask the SDK whether it can process a measurement

This read-only query combines camera calibration, intrinsic measurement
references and explicit context references. It does not change
processing settings. Capability is independent of reference quality and
may differ from the stricter reference requirements of
[`cuvis_reprocess()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_reprocess.md).

## Usage

``` r
cuvis_can_process(
  ctx,
  measurement,
  mode = "reflectance",
  allow_recalib = FALSE
)
```

## Arguments

- ctx:

  A cuvis_processing_context with references set.

- measurement:

  A cuvis_measurement to reprocess.

- mode:

  Character. Target processing mode: `"reflectance"` (default),
  `"spectral_radiance"`, `"dark_subtract"`, `"raw"`, or `"preview"`.

- allow_recalib:

  Logical. Allow recalibration if needed. Default `FALSE`.

## Value

A scalar logical. SDK errors propagate.
