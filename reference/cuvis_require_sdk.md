# Require the SDK build specified by a processing protocol

Call after
[`cuvis_init()`](https://cttir.github.io/cuvis.r/reference/cuvis_init.md)
and before opening data. Processing a sensor capture with a different
SDK can change reconstructed values and quality words even with the same
factory and reference files. Use independently recorded expectations and
a fresh R process for each SDK.

## Usage

``` r
cuvis_require_sdk(version, sha256 = NULL)
```

## Arguments

- version:

  Exact text returned by
  [`cuvis_version()`](https://cttir.github.io/cuvis.r/reference/cuvis_version.md)
  in the approved environment, including the build identifier.

- sha256:

  Optional expected SHA-256 of the SDK shared library. Supplying a
  digest requires a unique, readable Linux SDK mapping. With NULL only
  the version is required. The digest covers the mapped library file on
  disk. Keep that installation immutable during use.

## Value

Invisibly, a list containing `sdk`, `sdk_sha256` (NA if unknown) and
`binary_checked`. An unmet requirement raises `cuvis_error_identity`.
This check does not verify dependencies, settings or calibration.

## Examples

``` r
if (FALSE) { # \dontrun{
spec <- readRDS("approved-sdk.rds")
cuvis_init()
identity <- cuvis_require_sdk(spec$version, spec$sha256)
} # }
```
