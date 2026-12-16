# Audit acquisition settings, recorded references and processing capability

Read evidence from a single open session. This function never installs
alternative references or processes a frame. Original measurement links
and the SDK context are examined independently. All processing probes
disallow recalibration.

## Usage

``` r
cuvis_calibration_audit(
  session,
  slots = NULL,
  modes = c("raw", "dark_subtract", "reflectance", "spectral_radiance"),
  verify_content = FALSE,
  source_sha256 = NULL
)
```

## Arguments

- session:

  An open
  [`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).

- slots:

  One-based physical slot indices, or NULL for all slots.

- modes:

  Exact, distinct processing mode names as in
  [`cuvis_reprocess()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_reprocess.md).

- verify_content:

  Compare decoded cube and spectral calibration channels in 16-row
  blocks. This requires extra SDK reads.

- source_sha256:

  Optional expected file SHA-256, checked before reading.

## Value

A list with `acquisition`, `references` and `capabilities` data frames
and a `provenance` list. Missing slots are retained in acquisition only.
SDK errors propagate. Absent evidence stays missing.

## Details

`acquisition` retains original frame flags and capture capabilities.
`references` compares each typed session reference to the frame, and the
session reference to the explicit one read from the processing context.
`temperature_delta` subtracts the reference reading from the frame
reading. Zero sensor temperature means unavailable. Exposure comparisons
are exact. `identity_match` requires matching capture metadata,
calibration ID and decoded content. Without content verification a
positive match is unknown. Quality counts cover the complete reference
cube grid. Exclusions and unresolved pixels are counted separately for
each reference copy. `quality_match` compares the original and context
quality matrices. A reference link records a string, without resolving
that path.

`capabilities` compares the SDK response with session references loaded
(`capable`) and with automatic loading disabled (`implicit_capable`).
Intrinsic references can still be available in the second context. The
SDK does not expose a complete trace of the internal calculation.
`provenance` identifies the source, runtime, settings and context. Equal
fingerprints cannot establish suitability or calibration accuracy.
Evaluate the original and effective pixel and frame flags separately
with
[`cuvis_quality()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_quality.md).
Capability alone never approves quantitative use.

## Examples

``` r
if (FALSE) { # \dontrun{
cuvis_init()
s <- cuvis_session("session.cu3s")
audit <- cuvis_calibration_audit(s, slots = 1L, verify_content = TRUE)
audit$references
audit$capabilities
cuvis_shutdown()
} # }
```
