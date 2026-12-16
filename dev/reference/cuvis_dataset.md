# Open a recording and catalogue its companion files

Open a recording and catalogue its companion files

## Usage

``` r
cuvis_dataset(recording, directory = NULL)
```

## Arguments

- recording:

  Explicit path to one local or mounted `.cu3s` file.

- directory:

  Optional companion directory to index recursively. This can be on a
  different volume. The directory is not scanned by default.

## Value

A list with `session`, `info` and an `assets` data frame containing
relative names, paths, roles and byte sizes. The session is
process-local.

## Details

Initialise the SDK once with
[`cuvis_init()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_init.md).
The recording is opened with
[`cuvis_session()`](https://cttir.github.io/cuvis.r/dev/reference/cuvis_session.md).
No files are copied. Deduplication notes are catalogued as text and
never followed as instructions. Confirm the recording's identity against
the project manifest before analysis. Roles are based on file extensions
and ENVI header pairs. They do not establish frame correspondence,
wavelength calibration or provenance. Ordinary photos and presentation
videos have their own coordinates and time bases. Only the session
supplies spectral measurements.

## Examples

``` r
if (FALSE) { # \dontrun{
cuvis_init()
d <- cuvis_dataset("recording.cu3s", "companions")
d$info
subset(d$assets, role == "photo")
m <- cuvis_get_measurement(d$session, 1)
cuvis_channels(m)
} # }
```
