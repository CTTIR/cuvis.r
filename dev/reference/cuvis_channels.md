# Inspect and read a measurement's data channels

Inspect and read a measurement's data channels

## Usage

``` r
cuvis_channels(measurement)

cuvis_read_channel(measurement, key, rows = NULL, cols = NULL, bands = NULL)
```

## Arguments

- measurement:

  A
  [`cuvis_get_measurement()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_get_measurement.md)
  result or reference.

- key:

  Exact channel key returned by `cuvis_channels()`.

- rows, cols, bands:

  Optional one-based image indices as in
  [`cuvis_get_cube()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_get_cube.md).

## Value

`cuvis_channels()` returns a data frame of SDK keys, type names and
integer codes. Unsupported entries, including empty keys, remain
visible. `cuvis_read_channel()` returns an image array, a string, or a
named list of sensor or GPS fields. Sensor frame identifiers are decimal
strings. Channel availability can change after processing. Check for a
cube before reading preview or reference measurements. No image is
silently substituted.

## Examples

``` r
if (FALSE) { # \dontrun{
cuvis_init()
m <- cuvis_get_measurement(cuvis_session("recording.cu3s"), 1)
if ("cube" %in% cuvis_channels(m)$key) cuvis_read_channel(m, "cube", 1, 1)
} # }
```
