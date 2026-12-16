# Open a single measurement or reference file

Opens a standalone `.cu3` file with the SDK measurement loader. Keep any
companion fragments in their original directory under their original
names. This operation does not assign a reference role or reprocess
data.

## Usage

``` r
cuvis_snapshot(path)
```

## Arguments

- path:

  Local path to one `.cu3` file.

## Value

A `cuvis_measurement` for
[`cuvis_get_metadata()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_get_metadata.md),
[`cuvis_channels()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_channels.md)
or
[`cuvis_read_channel()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_channels.md).
For a `.cu3s` recording use
[`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).
