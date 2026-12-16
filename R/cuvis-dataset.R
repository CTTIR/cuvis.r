#' Open a recording and catalogue its companion files
#'
#' @param recording Explicit path to one local or mounted `.cu3s` file.
#' @param directory Optional companion directory to index recursively. This
#'   can be on a different volume. The directory is not scanned by default.
#' @details Initialise the SDK once with [cuvis_init()]. The recording is
#'   opened with [cuvis_session()]. No files are copied. Deduplication notes
#'   are catalogued as text and never followed as instructions. Confirm the
#'   recording's identity against the project manifest before analysis.
#'   Roles are based on file extensions and ENVI header pairs. They do not
#'   establish frame correspondence, wavelength calibration or provenance.
#'   Ordinary photos and presentation videos have their own coordinates and
#'   time bases. Only the session supplies spectral measurements.
#' @return A list with `session`, `info` and an `assets` data frame containing
#'   relative names, paths, roles and byte sizes. The session is process-local.
#' @examples
#' \dontrun{
#' cuvis_init()
#' d <- cuvis_dataset("recording.cu3s", "companions")
#' d$info
#' subset(d$assets, role == "photo")
#' m <- cuvis_get_measurement(d$session, 1)
#' cuvis_channels(m)
#' }
#' @export
cuvis_dataset <- function(recording, directory = NULL) {
  if (!is.null(directory)) {
    directory <- .cuvis_path(directory, "directory")
    if (!dir.exists(directory) || file.access(directory, 4L) != 0L) {
      cli_abort("Companion directory does not exist or cannot be read.")
    }
    directory <- normalizePath(directory, mustWork = TRUE)
  }
  session <- cuvis_session(recording)
  info <- cuvis_session_info(session)
  paths <- if (is.null(directory)) character() else list.files(directory, recursive = TRUE)
  full <- if (length(paths)) file.path(directory, paths) else character()
  sizes <- if (length(full)) file.size(full) else numeric()
  if (anyNA(sizes)) cli_abort("Cannot determine the size of every companion file.")
  roles <- c(cu3s = "session", png = "photo", jpg = "photo", jpeg = "photo",
             mp4 = "video", avi = "video", mov = "video", hdr = "envi_header",
             tif = "tiff", tiff = "tiff", json = "json", xml = "xml",
             pptx = "presentation", md = "text", txt = "text")
  ext <- tolower(tools::file_ext(paths))
  role <- unname(roles[ext])
  role[is.na(role)] <- "other"
  stems <- tools::file_path_sans_ext(paths[ext == "hdr"])
  role[paths %in% stems | (ext %in% c("dat", "raw", "img") &
                            tools::file_path_sans_ext(paths) %in% stems)] <- "envi_data"
  assets <- data.frame(name = paths, path = full, role = role, bytes = sizes)
  list(session = session, info = info, assets = assets)
}
