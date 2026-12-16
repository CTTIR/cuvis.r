# Read a Physical Slot Without Implicit Reprocessing

Fetches a fresh measurement, leaving previously returned measurements
untouched. Explicit modes process this fresh handle. Native stored
values retain their encoding. The caller must qualify units before
scaling them. Frame flags, cube quality bits and pan quality bits have
separate meanings. Reference link fingerprints alone do not prove
effective calibration. Use
[`cuvis_quality()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_quality.md)
with the corresponding quality matrix on each read. For explicit
processing, `before$measurement_flags` retains the original word and
`frame_flags` equals `after$measurement_flags`. Processing may clear
warnings and change pixel values even when the mode stays the same.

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
  allow_recalib = FALSE,
  quality_layout = "sdk",
  effective_quality_layout = "sdk"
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

- quality_layout:

  Stored quality order. The default "sdk" preserves
  [`cuvis_read_channel()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_channels.md)
  order. Choose "column_major" only with independent evidence for this
  recording and plane. For a full SDK quality matrix `q` it gives
  `t(matrix(as.vector(q), nrow = ncol(q), ncol = nrow(q)))`. Native code
  computes the selected cells on the original full grid. Spectral and
  pan values remain unchanged.

- effective_quality_layout:

  Quality order after explicit processing, independently "sdk" or
  "column_major". A stored read uses `quality_layout` for both copies
  and requires this argument at default.

## Value

A list with status (ok, unavailable or missing), slot, key, values,
wavelengths, integer quality matrix when available, frame flags, channel
descriptors, before and after metadata, selection and provenance.
`quality` describes the returned image. `stored_quality` retains the
original spatial selection when available on a matching grid, otherwise
it is `NULL`. Provenance records `stored_quality_available` and
`stored_quality_status` ("available", "missing_plane",
"no_stored_image", "grid_mismatch" or "not_applicable"). A sensor-only
recording can lack a stored cube. A missing plane for an existing cube
is unresolved evidence. Matching dimensions alone do not prove spatial
registration. Missing and unavailable results have NULL values. SDK
failures propagate.
