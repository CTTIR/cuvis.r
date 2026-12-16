# Set a Calibration Reference

Assigns a reference measurement (dark, white, etc.) to a processing
context.

## Usage

``` r
cuvis_set_reference(ctx, measurement, type = NULL)
```

## Arguments

- ctx:

  A cuvis_processing_context object.

- measurement:

  A cuvis_measurement object (the reference frame).

- type:

  Exact role name, one of `"dark"`, `"white"`, `"white_dark"`,
  `"sprad"`, or `"distance"`. Only a typed
  [`cuvis_get_reference()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session_info.md)
  result can supply its role automatically. A conflicting role is
  rejected. Verify reference identity, exposure, geometry and
  calibration independently.

## Value

Invisible `ctx`. The reference is stored in the SDK processing context
behind the external pointer, so it takes effect whether or not the
returned object is kept; check it with
[`cuvis_has_reference()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_has_reference.md).

## Examples

``` r
# Runs only where the proprietary Cubert CUVIS SDK and its sample data
# are installed; elsewhere cuvis_available() is FALSE and nothing happens.
if (cuvis_available() && !is.null(cuvis_sample_data("test_mesu.cu3s"))) {
  cuvis_init()
  session <- cuvis_session(cuvis_sample_data("test_mesu.cu3s"))
  ctx <- cuvis_processing_context(session)
  dark <- cuvis_get_reference(session, "dark")
  if (!is.null(dark)) {
    cuvis_set_reference(ctx, dark, type = "dark")
  }
}
```
