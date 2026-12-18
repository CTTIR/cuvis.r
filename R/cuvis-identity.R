#' Require the SDK build specified by a processing protocol
#'
#' Call after [cuvis_init()] and before opening data. Processing a sensor
#' capture with a different SDK can change reconstructed values and quality
#' words even with the same factory and reference files. Use independently
#' recorded expectations and a fresh R process for each SDK.
#'
#' @param version Exact text returned by [cuvis_version()] in the approved
#'   environment, including the build identifier.
#' @param sha256 Optional expected SHA-256 of the SDK shared library.
#'   Supplying a digest requires a unique, readable Linux SDK mapping.
#'   With NULL only the version is required. The digest covers the mapped
#'   library file on disk. Keep that installation immutable during use.
#' @return Invisibly, a list containing `sdk`, `sdk_sha256` (NA if unknown)
#'   and `binary_checked`. An unmet requirement raises `cuvis_error_identity`.
#'   This check does not verify dependencies, settings or calibration.
#' @examples
#' \dontrun{
#' spec <- readRDS("approved-sdk.rds")
#' cuvis_init()
#' identity <- cuvis_require_sdk(spec$version, spec$sha256)
#' }
#' @export
cuvis_require_sdk <- function(version, sha256 = NULL) {
  fail <- function(message) {
    cli_abort(message, class = c("cuvis_error_identity", "cuvis_error"))
  }
  text <- function(x) {
    is.character(x) && !is.object(x) && is.null(dim(x)) &&
      length(x) == 1L && !is.na(x) && nzchar(trimws(x))
  }
  if (!text(version) || (!is.null(sha256) &&
      (!text(sha256) || !grepl("^[0-9a-fA-F]{64}$", sha256)))) {
    fail("Supply one exact SDK version and an optional library SHA-256.")
  }
  if (!cuvis_is_initialized()) fail("Initialise the SDK first.")
  observed <- cuvis_version()
  if (!identical(observed, unname(version))) {
    fail("SDK build mismatch. Restart R with the approved SDK.")
  }
  binary <- .cuvis_binary_sha()
  if (!is.null(sha256) && !identical(binary, tolower(unname(sha256)))) {
    fail("SDK library digest unavailable or different from the required SHA-256.")
  }
  invisible(list(sdk = observed, sdk_sha256 = binary,
                 binary_checked = !is.null(sha256)))
}

.cuvis_binary_path <- function(lines) {
  paths <- unique(sub("^[^/]*", "", grep(
    "/libcuvis[.]so([.][0-9]+)*( [(]deleted[)])?$", lines, value = TRUE
  )))
  if (length(paths) == 1L && !endsWith(paths, " (deleted)")) paths else NULL
}
