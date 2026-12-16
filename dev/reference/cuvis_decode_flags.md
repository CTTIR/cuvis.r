# Decode SDK quality flags without changing the source words

Frame flags are unsigned 32-bit measurement metadata. A cube info word
applies to the whole spectrum at one pixel. A pan info word refers only
to its pan pixel. The two planes must remain separate. The decoder uses
the named bit definitions in the CUVIS 3.5.3 and 3.6.1 headers and works
with a stub build. Multiple reasons may be present at the same position.

## Usage

``` r
cuvis_decode_flags(flags, scope = "frame")
```

## Arguments

- flags:

  Numeric vector or array of unsigned words. Missing values propagate.
  Pass high frame bits as exact numeric values.

- scope:

  Exact word family, one of "frame", "cube" or "pan".

## Value

A list of input words `raw`, numeric `known_bits` and `unknown_bits`,
logical `missing`, a named list `flags` of logical masks with the input
dimensions, and `dictionary` giving the scope, bit, reason, SDK symbol
and meaning. Zero means no reported flag.

## Examples

``` r
x <- cuvis_decode_flags(c(0, 80, 2^31, NA))
x$flags$dark_temp
#> [1] FALSE  TRUE FALSE    NA
x$unknown_bits
#> [1]          0          0 2147483648         NA
cuvis_decode_flags(matrix(c(0L, 24L), 1), "cube")$dictionary
#>   scope bit                         reason
#> 1  cube   1                overilluminated
#> 2  cube   2                      bad_pixel
#> 3  cube   4      overilluminated_reference
#> 4  cube   8 underflow_measurement_min_dark
#> 5  cube  16       underflow_white_min_dark
#> 6  cube  32        reference_calc_overflow
#> 7  cube  64                     incomplete
#>                                           symbol
#> 1                CUVIS_MESU_INFO_OVERILLUMINATED
#> 2                      CUVIS_MESU_INFO_BAD_PIXEL
#> 3      CUVIS_MESU_INFO_OVERILLUMINATED_REFERENCE
#> 4 CUVIS_MESU_INFO_UNDERFLOW_MEASUREMENT_MIN_DARK
#> 5       CUVIS_MESU_INFO_UNDERFLOW_WHITE_MIN_DARK
#> 6        CUVIS_MESU_INFO_REFERENCE_CALC_OVERFLOW
#> 7                     CUVIS_MESU_INFO_INCOMPLETE
#>                                            meaning
#> 1                                     Overexposure
#> 2                                        Bad pixel
#> 3                      Overexposed white reference
#> 4           Measurement darker than dark reference
#> 5       White reference darker than dark reference
#> 6 Reflectance calculation reached the format limit
#> 7                              Incomplete spectrum
```
