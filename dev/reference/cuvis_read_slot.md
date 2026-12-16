# Read a Physical Slot Without Implicit Reprocessing

Fetches a fresh measurement, leaving previously returned measurements
untouched. Explicit modes process this fresh handle. Native stored
values retain their encoding. The caller must qualify units before
scaling them. Frame flags, cube quality bits and pan quality bits have
separate meanings. Reference link fingerprints alone do not prove
effective calibration.

## Usage

``` r
cuvis_read_slot(
  session,
  slot,
  key = "cube",
  rows = NULL,
  cols = NULL,
  bands = NULL,
  mode = "stored",
  allow_recalib = FALSE
)
```

## Arguments

- session:

  An open
  [`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).

- slot:

  One-based original physical slot, including gaps.

- key:

  Exact channel key returned by
  [`cuvis_channels()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_channels.md).

- rows, cols, bands:

  Optional one-based image indices as in
  [`cuvis_get_cube()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_get_cube.md).

- mode:

  Exact processing mode from
  [`cuvis_reprocess()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_reprocess.md)
  or "stored".

- allow_recalib:

  Permit recalibration only during explicit processing.

## Value

A list with status (ok, unavailable or missing), slot, key, values,
wavelengths, integer quality matrix when available, frame flags, channel
descriptors, before and after metadata, selection and provenance.
Missing and unavailable results have NULL values. SDK failures
propagate.
