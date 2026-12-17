# Create a reader for a sequence of physical slots

The returned function accepts `slot`, `key`, `rows`, `cols` and `bands`
with the same defaults and result as
[`cuvis_read_slot()`](https://cttir.github.io/cuvis.r/reference/cuvis_read_slot.md).
It keeps one session and processing mode. Explicit processing loads the
embedded references once, on the first present measurement. Each call
obtains a fresh measurement. Failed reads discard the processing
context.

## Usage

``` r
cuvis_slot_reader(session, mode = "stored")
```

## Arguments

- session:

  An open
  [`cuvis_session()`](https://cttir.github.io/cuvis.r/reference/cuvis_session.md).

- mode:

  Exact processing mode as in
  [`cuvis_read_slot()`](https://cttir.github.io/cuvis.r/reference/cuvis_read_slot.md).

## Value

A function for reading one physical slot at a time.

## Details

Use one reader per process while the SDK is initialized. Do not
serialize it or pass it to workers. This interface uses SDK quality
order and never recalibrates. Use
[`cuvis_read_slot()`](https://cttir.github.io/cuvis.r/reference/cuvis_read_slot.md)
for other policies. Retain the original and effective flags when
deciding whether to use the result.

## Examples

``` r
if (cuvis_available() && !is.null(cuvis_sample_data("test_mesu.cu3s"))) {
  cuvis_init()
  s <- cuvis_session(cuvis_sample_data("test_mesu.cu3s"))
  read <- cuvis_slot_reader(s)
  read(1L, rows = 1L, cols = 1L)$status
}
```
