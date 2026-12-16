# Index Physical Acquisition Slots

Preserves missing slots, decoder errors and decimal string identifiers.
Use the source digest, stream and physical slot as the identity. Neither
nominal FPS nor individual frame identifiers establish a time base. The
file is hashed once per call. Subsets preserve order and repetitions.

## Usage

``` r
cuvis_slot_index(session, source_sha256 = NULL, slots = NULL)
```

## Arguments

- session:

  An open
  [`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).

- source_sha256:

  Optional expected file SHA-256, checked before reading.

- slots:

  One-based physical slot indices, or NULL for all slots.

## Value

A data frame with status (ok, missing or error), one-based slot, frame
and sensor identifiers, millisecond timestamps, flags, modes,
acquisition fields and a channels list column. A compressed index is
provided only when the mapping to no-gaps indices is established. Sensor
temperature zero is the SDK sentinel for unavailable and returns `NA`.
Read the sensor channel directly to inspect the original value.
