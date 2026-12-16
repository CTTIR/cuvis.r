# Inspect a session and read embedded references

Inspect a session and read embedded references

## Usage

``` r
cuvis_session_info(session)

cuvis_get_reference(session, type)
```

## Arguments

- session:

  An open
  [`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).

- type:

  One of `"dark"`, `"white"`, `"white_dark"`, `"sprad"`, or
  `"distance"`. Lookup by type works even when an SDK cannot enumerate
  more references than regular frames.

## Value

`cuvis_session_info()` returns counts, nominal frame rate, operation
mode code (1 software, 2 internal, 3 external, 4 undefined) and SDK
hash. Missing optional properties are `NA`. The SDK hash is not a file
checksum. `cuvis_get_reference()` returns a measurement or `NULL` for an
absent type.

## Examples

``` r
if (FALSE) { # \dontrun{
cuvis_init()
s <- cuvis_session("recording.cu3s")
cuvis_session_info(s)
cuvis_get_reference(s, "dark")
} # }
```
