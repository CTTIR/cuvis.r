# Evaluate native or calibrated support for one measurement

Use the reported flags and the matching info plane of an original slot
from
[`cuvis_read_slot()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_read_slot.md).
The default requires a clean measurement and clean local info. Neither a
passing flag check nor a known processing mode establishes calibration,
reference identity, units or validity of a physiological interpretation.

## Usage

``` r
cuvis_quality(frame_flags, quality = NULL, domain = "reflectance")
```

## Arguments

- frame_flags:

  One unsigned measurement word, or `NA`.

- quality:

  A nonempty matrix of unsigned 16-bit pixel words in the same spatial
  order as the data, or `NULL` for an unavailable plane.

- domain:

  Exact string. "reflectance", "raw", "dark_subtract",
  "spectral_radiance" and "pan" require clean quality. "native" is
  limited to descriptive use of stored spectral values. "unknown" cannot
  establish eligibility.

## Value

A list retaining `domain`, `frame_flags`, `quality`, scalar
`frame_eligible`, local `pixel_eligible` and joint `eligible`. Matrix
results match the supplied plane. With a missing plane the local result
is scalar `NA`. Only `TRUE` indicates support. An exclusion is `FALSE`
and unresolved evidence is `NA`. Character vectors `frame_reasons` and
`pixel_reasons` name the observed flags. `evidence` records policy,
scope, unknown bits, overlapping pixel counts and the calibration
boundary. Counts are missing for an absent plane. A reprocessed
measurement can lose its original warnings. Check the stored and
effective words separately and require support from both on the same
grid before further calibration checks.

## Details

Only the explicitly selected "native" domain permits description of
stored spectral numbers with reference warnings. It retains frame bits 2
and 8 through 256 as warnings. Pan saturation (512) does not describe
spectral saturation. Spectral overexposure (1) and poor white balancing
(4) still block native use. Any known nonzero info bit excludes the
complete spectrum at its pixel. Absence of a plane or unknown bits never
create support. An explicit exclusion takes precedence over uncertainty.
Use separate calls with the matching plane for pan data.

## See also

[`cuvis_decode_flags()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_decode_flags.md)

## Examples

``` r
q <- matrix(c(0L, 16L, 24L, NA_integer_), 2L)
cuvis_quality(80L, q)$eligible
#>       [,1]  [,2]
#> [1,] FALSE FALSE
#> [2,] FALSE FALSE
native <- cuvis_quality(80L, q, domain = "native")
native$frame_reasons
#> [1] "dark_temp"  "white_temp"
native$eligible
#>       [,1]  [,2]
#> [1,]  TRUE FALSE
#> [2,] FALSE    NA
```
