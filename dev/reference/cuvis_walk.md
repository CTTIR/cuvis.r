# Process a sequence without accumulating a video in memory

Process a sequence without accumulating a video in memory

## Usage

``` r
cuvis_walk(session, FUN, indices = NULL, item_type = "no_gaps", ...)
```

## Arguments

- session:

  An open
  [`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).

- FUN:

  Function called with a measurement and its one-based index. For an
  explicitly requested dropped frame, the measurement is `NULL`.

- indices:

  Optional positive integer vector. Default visits the entire requested
  enumeration in order. All indices are checked before callbacks.

- item_type:

  Enumeration as in
  [`cuvis_get_measurement()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_get_measurement.md).

- ...:

  Additional arguments passed to `FUN`.

## Value

Invisibly, the indices visited.

## Details

Callback return values are discarded. Save small results or write each
frame to a separate destination. Keeping handles or cubes in the
callback's enclosing environment defeats memory bounds. Errors stop the
walk. The SDK stays initialised. For temporal analysis use capture
times, since the nominal rate may be absent and intervals may vary.

## Examples

``` r
if (FALSE) { # \dontrun{
cuvis_init()
s <- cuvis_session("recording.cu3s")
cuvis_walk(s, function(m, i) {
  if (!is.null(m)) print(c(i, cuvis_get_metadata(m)$capture_time))
}, item_type = "all_frames")
} # }
```
