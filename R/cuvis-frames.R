#' Inspect a session and read embedded references
#'
#' @param session An open [cuvis_session()].
#' @param type One of `"dark"`, `"white"`, `"white_dark"`, `"sprad"`, or
#'   `"distance"`. Lookup by type works even when an SDK cannot
#'   enumerate more references than regular frames.
#' @return `cuvis_session_info()` returns counts, nominal frame rate, operation
#'   mode code (1 software, 2 internal, 3 external, 4 undefined) and SDK hash.
#'   Missing optional properties are `NA`. The SDK hash is not a file checksum.
#'   `cuvis_get_reference()` returns a measurement or `NULL` for an absent type.
#' @examples
#' \dontrun{
#' cuvis_init()
#' s <- cuvis_session("recording.cu3s")
#' cuvis_session_info(s)
#' cuvis_get_reference(s, "dark")
#' }
#' @export
cuvis_session_info <- function(session) {
  .cuvis_check_class(session, "cuvis_session", "session")
  list(
    frames = cuvis_session_count(session),
    slots = cuvis_session_count(session, "all_frames"),
    references = cuvis_session_count(session, "references"),
    fps = cuvis_session_fps(session),
    operation_mode = .cuvis_sdk_call(.Call("rcuvis_session_mode", session$handle)),
    hash = .cuvis_sdk_call(.Call("rcuvis_session_get_hash", session$handle))
  )
}

#' @rdname cuvis_session_info
#' @export
cuvis_get_reference <- function(session, type) {
  .cuvis_check_class(session, "cuvis_session", "session")
  if (!is.character(type) || length(type) != 1L || !type %in% names(.ref_type_lookup)) {
    cli_abort("Use one reference type from {.or {.val {names(.ref_type_lookup)}}}.")
  }
  handle <- .cuvis_sdk_call(.Call("rcuvis_session_reference", session$handle,
                                  .ref_type_lookup[[type]]))
  if (is.null(handle)) return(NULL)
  structure(list(handle = handle, session_path = session$path,
                 item_type = "references", reference_type = type),
            class = "cuvis_measurement")
}

#' Inspect and read a measurement's data channels
#'
#' @param measurement A [cuvis_get_measurement()] result or reference.
#' @param key Exact channel key returned by `cuvis_channels()`.
#' @param rows,cols,bands Optional one-based image indices as in [cuvis_get_cube()].
#' @return `cuvis_channels()` returns a data frame of SDK keys, type names and
#'   integer codes. Unsupported entries, including empty keys, remain visible.
#'   `cuvis_read_channel()` returns an image array, a string, or a named list
#'   of sensor or GPS fields. Sensor frame identifiers are decimal strings.
#'   Channel availability can change after processing. Check for a cube before
#'   reading preview or reference measurements. No image is silently substituted.
#' @examples
#' \dontrun{
#' cuvis_init()
#' m <- cuvis_get_measurement(cuvis_session("recording.cu3s"), 1)
#' if ("cube" %in% cuvis_channels(m)$key) cuvis_read_channel(m, "cube", 1, 1)
#' }
#' @export
cuvis_channels <- function(measurement) {
  .cuvis_check_class(measurement, "cuvis_measurement", "measurement")
  codes <- .cuvis_sdk_call(.Call("rcuvis_mesu_channels", measurement$handle))
  types <- c("unsupported", "image", "gps", "string", "sensor")
  data.frame(key = names(codes), type = types[match(codes, 0:4, nomatch = 1L)],
             code = unname(codes), stringsAsFactors = FALSE, row.names = NULL)
}

#' @rdname cuvis_channels
#' @export
cuvis_read_channel <- function(measurement, key, rows = NULL, cols = NULL,
                               bands = NULL) {
  if (!is.character(key) || length(key) != 1L || is.na(key) || !nzchar(key)) {
    cli_abort("Supply one nonempty channel key.")
  }
  channels <- cuvis_channels(measurement)
  at <- which(channels$key == key)
  if (length(at) != 1L || channels$type[at] == "unsupported") {
    cli_abort("Missing, ambiguous or unsupported channel {.val {key}}.",
              class = c("cuvis_error_channel", "cuvis_error"))
  }
  if (channels$type[at] == "image") {
    return(.cuvis_image(measurement, key, rows, cols, bands))
  }
  if (!is.null(rows) || !is.null(cols) || !is.null(bands)) {
    cli_abort("Only image channels support subsetting.")
  }
  .cuvis_sdk_call(.Call("rcuvis_mesu_aux", measurement$handle, key, channels$code[at]))
}

.cuvis_indices <- function(x, axis) {
  if (is.null(x)) return(NULL)
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      any(!is.finite(x)) || any(x < 1 | x > .Machine$integer.max | x != floor(x))) {
    cli_abort("{axis} must contain positive whole indices.")
  }
  as.integer(x)
}

.cuvis_image <- function(measurement, key, rows, cols, bands, only = FALSE) {
  .cuvis_check_class(measurement, "cuvis_measurement", "measurement")
  .cuvis_sdk_call(.Call("rcuvis_mesu_image", measurement$handle, key,
                        .cuvis_indices(rows, "rows"), .cuvis_indices(cols, "cols"),
                        .cuvis_indices(bands, "bands"), only))
}

#' Process a sequence without accumulating a video in memory
#'
#' @param session An open [cuvis_session()].
#' @param FUN Function called with a measurement and its one-based index.
#'   For an explicitly requested dropped frame, the measurement is `NULL`.
#' @param indices Optional positive integer vector. Default visits the entire
#'   requested enumeration in order. All indices are checked before callbacks.
#' @param item_type Enumeration as in [cuvis_get_measurement()].
#' @param ... Additional arguments passed to `FUN`.
#' @details Callback return values are discarded. Save small results or write
#'   each frame to a separate destination. Keeping handles or cubes in the
#'   callback's enclosing environment defeats memory bounds. Errors stop the
#'   walk. The SDK stays initialised. For temporal analysis use capture times,
#'   since the nominal rate may be absent and intervals may vary.
#' @return Invisibly, the indices visited.
#' @examples
#' \dontrun{
#' cuvis_init()
#' s <- cuvis_session("recording.cu3s")
#' cuvis_walk(s, function(m, i) {
#'   if (!is.null(m)) print(c(i, cuvis_get_metadata(m)$capture_time))
#' }, item_type = "all_frames")
#' }
#' @export
cuvis_walk <- function(session, FUN, indices = NULL, item_type = "no_gaps", ...) {
  FUN <- match.fun(FUN)
  n <- cuvis_session_count(session, item_type)
  if (is.null(indices)) {
    indices <- seq_len(n)
  } else {
    indices <- .cuvis_indices(indices, "indices")
    if (any(indices > n)) cli_abort("Frame index out of range for {.val {item_type}}.")
  }
  for (i in indices) {
    m <- cuvis_get_measurement(session, i, item_type)
    FUN(m, i, ...)
    # SDK buffers are external to R's heap and do not trigger collection.
    rm(m)
    invisible(gc())
  }
  invisible(indices)
}
