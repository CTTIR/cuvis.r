.cuvis_factory_error <- function(message) {
  cli_abort(message, class = c("cuvis_error_factory", "cuvis_error"))
}

.cuvis_pinned_file <- function(path, pin) {
  path <- .cuvis_path(path, "path")
  if (!is.character(pin) || length(pin) != 1L || !is.null(dim(pin)) ||
        is.na(pin) || !grepl("^[0-9a-fA-F]{64}$", pin) ||
        !file.exists(path) || dir.exists(path) ||
        !identical(unname(tolower(pin)), .cuvis_file_sha(path))) {
    .cuvis_factory_error("Expected a readable file with the supplied SHA-256.")
  }
  normalizePath(path, mustWork = TRUE)
}

.cuvis_snapshot_parts <- function(path, pins) {
  stem <- tools::file_path_sans_ext(basename(path))
  files <- list.files(dirname(path), pattern = "[.]tiff?$", ignore.case = TRUE)
  files <- files[startsWith(files, paste0(stem, "_"))]
  suffix <- substring(files, nchar(stem) + 1L)
  if (is.null(pins) && !length(files)) return(character())
  if (!is.character(pins) || anyDuplicated(names(pins)) ||
        length(files) != length(pins) || !setequal(names(pins), suffix)) {
    .cuvis_factory_error("Supply exact named hashes for all TIFF fragments.")
  }
  for (i in seq_along(files)) {
    .cuvis_pinned_file(file.path(dirname(path), files[i]), pins[[suffix[i]]])
  }
  tolower(pins[suffix])
}

.cuvis_snapshot_links <- function(m) {
  keys <- cuvis_channels(m)$key
  keys <- keys[endsWith(keys, "_ref")]
  if (anyDuplicated(keys) || !all(keys %in% c("dark_ref", "white_ref"))) {
    .cuvis_factory_error("Unsupported or ambiguous snapshot references.")
  }
  links <- vapply(keys, function(key) {
    value <- cuvis_read_channel(m, key)
    if (!is.character(value) || length(value) != 1L || is.na(value) ||
          !grepl("^(/|[A-Za-z]:[/\\\\])", value) ||
          !grepl("[.]cu3$", value, ignore.case = TRUE)) {
      .cuvis_factory_error("An original reference link is unresolved.")
    }
    normalizePath(value, mustWork = TRUE)
  }, character(1))
  names(links) <- sub("_ref$", "", keys)
  links
}

.cuvis_snapshot_refs <- function(m, capture, pins, path) {
  roles <- c("dark", "white")
  links <- .cuvis_snapshot_links(m)
  if (!is.character(pins) || length(pins) != 2L ||
        !setequal(names(pins), roles) || !setequal(names(links), roles) ||
        anyDuplicated(c(path, links)) || anyDuplicated(tolower(pins))) {
    .cuvis_factory_error("Require separate, pinned original dark and white files.")
  }
  out <- lapply(roles, function(role) {
    file <- .cuvis_pinned_file(links[[role]], pins[[role]])
    .cuvis_snapshot_parts(file, NULL)
    ref <- cuvis_snapshot(file)
    nested <- .cuvis_snapshot_links(ref)
    if (length(nested) && (role != "dark" ||
          !identical(nested, links["white"]))) {
      .cuvis_factory_error("A reference points outside its recorded pair.")
    }
    d <- .cuvis_ref_info(ref, FALSE)
    if (!isTRUE(d$device_sha256 == capture$device_sha256 &&
                 d$calibration_sha256 == capture$calibration_sha256 &&
                 d$factory_calibration > 0 &&
                 d$factory_calibration == capture$factory_calibration &&
                 d$mode == 0L)) {
      .cuvis_factory_error("A reference lacks matching device or calibration evidence.")
    }
    data.frame(role = role, sha256 = tolower(pins[[role]]), d)
  })
  list(links = links, records = do.call(rbind, out))
}

#' Reconstruct a pinned standalone sensor capture with its own factory
#'
#' Explicit opt-in for a sensor-only `.cu3` measurement with original dark
#' and white links. Only the supplied factory definition is staged in a
#' temporary directory. The SDK must report identical calibration IDs for
#' the source, factory and context. This route never assigns substitute
#' references. A successful reconstruction does not validate calibration.
#'
#' @param path Local `.cu3` measurement. Keep all original TIFF fragments.
#' @param factory Local `.daq` or `.xml` factory definition.
#' @param source_sha256,factory_sha256 Independent expected SHA-256 strings.
#' @param reference_sha256 Named character vector of file hashes for
#'   `dark` and `white`. The reader uses only the original SDK links.
#' @param companion_sha256 Named hashes of adjacent TIFF fragments, with
#'   suffixes such as `"_PANIMAGE.tiff"`. Use NULL if none exist.
#' @param role Source role. This workflow only accepts "measurement".
#' @param mode Only "reflectance" is supported by this workflow.
#' @inheritParams cuvis_read_channel
#' @return A list with selected `values`, `wavelengths`, `quality` in SDK
#'   order, `frame_flags`, `before` and `after` metadata, `references`,
#'   `acquisition`, `selection`, `channels` and `provenance`. Metadata may
#'   identify a source.
#'   Original and effective flags remain separate. Provenance records hashes,
#'   explicit context reference masks before and after processing and the
#'   unverified effective reference and calibration status. The SDK may use
#'   intrinsic references without exposing an internal calculation trace.
#' @examples
#' \dontrun{
#' cuvis_init()
#' pins <- readRDS("verified-hashes.rds")
#' x <- cuvis_read_snapshot(
#'   "measurement.cu3", "factory.daq",
#'   source_sha256 = pins$source, factory_sha256 = pins$factory,
#'   reference_sha256 = c(dark = pins$dark, white = pins$white),
#'   companion_sha256 = c("_PANIMAGE.tiff" = pins$pan),
#'   rows = 1:5, cols = 1:6
#' )
#' x$references
#' x$before$measurement_flags
#' cuvis_quality(x$frame_flags, x$quality)$frame_reasons
#' cuvis_shutdown()
#' }
#' @seealso [cuvis_snapshot()], [cuvis_calibration_audit()], [cuvis_quality()]
#' @export
cuvis_read_snapshot <- function(
    path, factory, source_sha256, factory_sha256, reference_sha256,
    companion_sha256 = NULL, role = "measurement", mode = "reflectance",
    rows = NULL, cols = NULL, bands = NULL) {
  if (!identical(role, "measurement") || !identical(mode, "reflectance")) {
    .cuvis_factory_error("Require a measurement and reflectance processing.")
  }
  rows <- .cuvis_indices(rows, "rows")
  cols <- .cuvis_indices(cols, "cols")
  bands <- .cuvis_indices(bands, "bands")
  path <- .cuvis_pinned_file(path, source_sha256)
  factory <- .cuvis_pinned_file(factory, factory_sha256)
  ext <- tolower(tools::file_ext(factory))
  if (!ext %in% c("daq", "xml")) {
    .cuvis_factory_error("Supply a factory definition in DAQ or XML format.")
  }
  parts <- .cuvis_snapshot_parts(path, companion_sha256)
  m <- cuvis_snapshot(path)
  before <- cuvis_get_metadata(m)
  capture <- .cuvis_capture(m)
  original <- .cuvis_channel_index(m)
  if (!isTRUE(before$processing_mode == 5L) ||
        any(original$key == "cube" & !is.na(original$bands))) {
    .cuvis_factory_error("This workflow requires a sensor-only measurement.")
  }
  refs <- .cuvis_snapshot_refs(m, capture, reference_sha256, path)
  directory <- tempfile("factory-")
  if (!dir.create(directory, mode = "0700")) {
    .cuvis_factory_error("Cannot create isolated factory directory.")
  }
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  staged <- file.path(directory, paste0("init.", ext))
  if (!file.copy(factory, staged, copy.mode = FALSE)) {
    .cuvis_factory_error("Cannot stage the factory definition.")
  }
  .cuvis_pinned_file(staged, factory_sha256)
  masks <- .cuvis_sdk_call(.Call(
    "rcuvis_factory_reflectance", m$handle, directory
  ))
  after <- cuvis_get_metadata(m)
  if (!isTRUE(after$processing_mode == 2L &&
               .cuvis_calibration_sha(m) == capture$calibration_sha256)) {
    .cuvis_factory_error("Unexpected processing mode or calibration change.")
  }
  ch <- .cuvis_channel_index(m)
  values <- cuvis_read_channel(m, "cube", rows, cols, bands)
  plane <- .cuvis_slot_plane(m, ch, "cube", rows, cols)
  if (!is.null(plane$quality) &&
        !identical(dim(plane$quality), dim(values)[1:2])) {
    .cuvis_factory_error("Incompatible effective quality grid.")
  }
  .cuvis_pinned_file(path, source_sha256)
  .cuvis_pinned_file(factory, factory_sha256)
  .cuvis_snapshot_parts(path, companion_sha256)
  for (name in names(refs$links)) {
    .cuvis_pinned_file(refs$links[[name]], reference_sha256[[name]])
  }
  provenance <- .cuvis_provenance(m, ch, mode, after, FALSE)
  provenance$source_sha256 <- tolower(source_sha256)
  provenance$factory_sha256 <- tolower(factory_sha256)
  provenance$companion_sha256 <- parts
  provenance$reference_sha256 <- tolower(reference_sha256)
  provenance$calibration_sha256 <- capture$calibration_sha256
  provenance$context_calibration_match <- TRUE
  provenance$reference_route <- "intrinsic"
  provenance$factory_mode <- "isolated"
  provenance$capable <- TRUE
  provenance$original_link_sha256 <- vapply(refs$links, .cuvis_sha, character(1))
  names(masks) <- c("before", "after")
  provenance$explicit_reference_masks <- masks
  provenance$calibration_verified <- FALSE
  provenance$quality_layout <- "sdk"
  provenance$stored_quality_status <- "no_stored_image"
  provenance$stored_quality_available <- FALSE
  list(
    status = "ok", role = role, key = "cube", values = values,
    wavelengths = attr(values, "wavelengths"), quality = plane$quality,
    stored_quality = NULL, frame_flags = after$measurement_flags,
    before = before, after = after, acquisition = capture,
    references = refs$records,
    channels = ch, selection = list(rows = rows, cols = cols, bands = bands),
    provenance = provenance
  )
}
