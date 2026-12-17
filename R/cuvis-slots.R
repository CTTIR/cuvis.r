.cuvis_sha <- function(object) {
  paste0(openssl::sha256(serialize(object, NULL, version = 3)), collapse = "")
}

.cuvis_file_sha <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  paste0(openssl::sha256(con), collapse = "")
}

.cuvis_channel_index <- function(m) {
  ch <- cuvis_channels(m)
  shapes <- matrix(NA_integer_, nrow(ch), 4L)
  for (j in which(ch$type == "image")) {
    dims <- .cuvis_sdk_call(.Call("rcuvis_mesu_image_shape", m$handle, ch$key[j]))
    if (!is.null(dims)) shapes[j, ] <- dims
  }
  colnames(shapes) <- c("height", "width", "bands", "format")
  cbind(ch, as.data.frame(shapes))
}

.cuvis_temperature <- function(x) {
  if (length(x) == 1L && is.finite(x) && x != 0) x else NA_real_
}

.cuvis_empty_slot <- function(sha) {
  row <- data.frame(slot = NA_integer_, source_sha256 = sha, status = "missing",
    error_class = NA_character_, compressed_index = NA_integer_,
    sdk_frame_id = NA_character_, sensor_frame_id = NA_character_,
    source_sequence = NA_real_, capture_time_ms = NA_real_, readout_time_ms = NA_real_,
    integration_time_ms = NA_real_, gain = NA_real_, temperature = NA_real_,
    frame_flags = NA_integer_, processing_mode = NA_integer_,
    capture_mode = NA_integer_, wavelength_sha256 = NA_character_)
  row$channels <- I(list(NULL))
  row
}

.cuvis_slot_row <- function(session, i, row) {
  tryCatch({
    m <- cuvis_get_measurement(session, i, "all_frames")
    if (is.null(m)) return(NULL)
    md <- cuvis_get_metadata(m)
    row$sdk_frame_id <- as.character(md$measurement_frame_id)
    row$source_sequence <- md$session_info_sequence_no
    row$capture_time_ms <- md$capture_time
    row$integration_time_ms <- md$integration_time
    row$frame_flags <- md$measurement_flags
    row$processing_mode <- md$processing_mode
    row$capture_mode <- md$processing_mode_at_capture
    ch <- .cuvis_channel_index(m)
    row$channels <- I(list(ch))
    if ("IMAGE_info" %in% ch$key) {
      sensor <- cuvis_read_channel(m, "IMAGE_info")
      row$sensor_frame_id <- as.character(sensor$raw_frame_id)
      row$readout_time_ms <- sensor$readout_time
      row$gain <- sensor$gain
      row$temperature <- .cuvis_temperature(sensor$temperature)
    }
    if (any(ch$key == "cube" & !is.na(ch$bands))) {
      wl <- cuvis_get_wavelengths(m)
      if (length(wl)) row$wavelength_sha256 <- .cuvis_sha(wl)
    }
    row$status <- "ok"
    row
  }, error = function(e) {
    row$status <- "error"
    row$error_class <- class(e)[1L]
    row
  })
}

#' Index Physical Acquisition Slots
#'
#' Preserves missing slots, decoder errors and decimal string identifiers.
#' Use the source digest, stream and physical slot as the identity. Neither
#' nominal FPS nor individual frame identifiers establish a time base.
#' The file is hashed once per call. Subsets preserve order and repetitions.
#'
#' @param session An open [cuvis_session()].
#' @param source_sha256 Optional expected file SHA-256, checked before reading.
#' @param slots One-based physical slot indices, or NULL for all slots.
#' @return A data frame with status (ok, missing or error), one-based slot,
#'   frame and sensor identifiers, millisecond timestamps, flags, modes,
#'   acquisition fields and a channels list column. A compressed index is
#'   provided only when the mapping to no-gaps indices is established.
#'   Sensor temperature zero is the SDK sentinel for unavailable and returns
#'   `NA`. Read the sensor channel directly to inspect the original value.
#' @export
cuvis_slot_index <- function(session, source_sha256 = NULL, slots = NULL) {
  info <- cuvis_session_info(session)
  if (is.null(slots)) slots <- seq_len(info$slots)
  if (length(slots)) slots <- .cuvis_indices(slots, "slots")
  if (any(slots > info$slots)) cli_abort("Physical slot out of range.")
  sha <- .cuvis_file_sha(session$path)
  if (!is.null(source_sha256) && !identical(tolower(source_sha256), sha)) {
    cli_abort("Source SHA-256 mismatch.", class = c("cuvis_error_checksum", "cuvis_error"))
  }
  u <- unique(slots)
  template <- .cuvis_empty_slot(sha)
  if (!length(u)) return(template[0, , drop = FALSE])
  # Empty slots have no measurement handle. Collect after real or failed
  # decodes to bound native memory without a full heap scan for each gap.
  result <- lapply(u, function(i) {
    row <- .cuvis_slot_row(session, i, template)
    if (!is.null(row)) invisible(gc())
    row
  })
  decoded <- !vapply(result, is.null, logical(1))
  x <- template[rep.int(1L, length(u)), , drop = FALSE]
  if (any(decoded)) x[decoded, ] <- do.call(rbind, result[decoded])
  x$slot <- u
  ok <- x$status == "ok"
  if (info$slots == info$frames) {
    x$compressed_index[ok] <- x$slot[ok]
  } else if (length(u) == info$slots && !any(x$status == "error") &&
             sum(ok) == info$frames) {
    x$compressed_index[ok] <- as.integer(rank(x$slot[ok]))
  }
  x <- x[match(slots, x$slot), , drop = FALSE]
  rownames(x) <- NULL
  x
}

.cuvis_binary_sha <- function() {
  # Only identify a library if this process has exactly one mapped SDK binary.
  tryCatch({
    if (!file.exists("/proc/self/maps")) return(NA_character_)
    lines <- readLines("/proc/self/maps", warn = FALSE)
    paths <- unique(sub("^[^/]*", "", grep("/libcuvis[.]so([.][0-9]+)*$", lines, value = TRUE)))
    if (length(paths) != 1L) return(NA_character_)
    .cuvis_file_sha(paths)
  }, error = function(e) NA_character_)
}

.cuvis_settings_sha <- function() {
  dir <- .cuvis_state$settings_dir
  if (is.null(dir) || !dir.exists(dir)) return(NA_character_)
  files <- sort(list.files(dir, recursive = TRUE, all.files = TRUE))
  if (!length(files)) return(NA_character_)
  .cuvis_sha(vapply(files, function(f) .cuvis_file_sha(file.path(dir, f)), character(1)))
}

.cuvis_provenance <- function(m, ch, mode, md, allow_recalib) {
  text <- intersect(ch$key[ch$type == "string"], c("settings_rec", "settings_proc",
      "dark_ref", "white_ref", "white_dark_ref", "spradcalib_ref", "distancecalib_ref"))
  links <- vapply(text, function(k) .cuvis_sha(cuvis_read_channel(m, k)), character(1))
  if (is.null(.cuvis_state$binary_sha256)) .cuvis_state$binary_sha256 <- .cuvis_binary_sha()
  list(sdk = cuvis_version(), mode = mode, allow_recalib = allow_recalib,
       sdk_sha256 = .cuvis_state$binary_sha256,
       settings_sha256 = if (mode == "stored") NA_character_ else .cuvis_settings_sha(),
       factory_calibration = md$factory_calibration, link_sha256 = links,
       effective_references_verified = FALSE,
       cacheable = identical(mode, "stored"))
}

.cuvis_grid <- function(ch, key) {
  i <- ch$key == key
  c(ch$height[i], ch$width[i])
}

.cuvis_aligned_quality <- function(m, info, rows, cols) {
  .cuvis_sdk_call(.Call(
    "rcuvis_aligned_quality", m$handle, info,
    .cuvis_indices(rows, "rows"), .cuvis_indices(cols, "cols")
  ))
}

.cuvis_slot_plane <- function(m, ch, key, rows, cols, layout = "sdk") {
  info <- switch(key, cube = "cube_info_layer", pan = "pan_info_layer", NULL)
  if (is.null(info)) return(list(status = "not_applicable"))
  img <- which(ch$key == key)
  if (!length(img) || (length(img) == 1L && is.na(ch$bands[img]))) {
    return(list(status = "no_stored_image"))
  }
  at <- which(ch$key == info)
  if (!length(at) || (length(at) == 1L && is.na(ch$bands[at]))) {
    return(list(status = "missing_plane"))
  }
  if (length(img) != 1L || length(at) != 1L || ch$bands[at] != 1L ||
      !identical(.cuvis_grid(ch, key), .cuvis_grid(ch, info))) {
    cli_abort("Quality plane is incompatible with the selected image.")
  }
  q <- if (layout == "column_major") {
    .cuvis_aligned_quality(m, info, rows, cols)
  } else {
    cuvis_read_channel(m, info, rows, cols)
  }
  if (length(dim(q)) != 3L || dim(q)[3L] != 1L ||
      any(!is.finite(q) | q < 0 | q > 65535L | q != floor(q))) {
    cli_abort("Quality plane is incompatible with the selected image.")
  }
  list(status = "available", quality = matrix(as.integer(q), nrow(q), ncol(q)))
}

#' Read a Physical Slot Without Implicit Reprocessing
#'
#' Fetches a fresh measurement, leaving previously returned measurements
#' untouched. Explicit modes process this fresh handle. Native stored values
#' retain their encoding. The caller must qualify units before scaling them.
#' Frame flags, cube quality bits and pan quality bits have separate meanings.
#' Reference link fingerprints alone do not prove effective calibration.
#' Use [cuvis_quality()] with the corresponding quality matrix on each read.
#' For explicit processing, `before$measurement_flags` retains the original
#' word and `frame_flags` equals `after$measurement_flags`. Processing may clear
#' warnings and change pixel values even when the mode stays the same.
#'
#' @inheritParams cuvis_read_channel
#' @param session An open [cuvis_session()].
#' @param slot One-based original physical slot, including gaps.
#' @param mode Exact processing mode from [cuvis_reprocess()] or "stored".
#' @param allow_recalib Permit recalibration only during explicit processing.
#' @param quality_layout Stored quality order. The default "sdk" preserves
#'   [cuvis_read_channel()] order. Choose "column_major" only with independent
#'   evidence for this recording and plane. For a full SDK quality matrix
#'   `q` it gives `t(matrix(as.vector(q), nrow = ncol(q), ncol = nrow(q)))`.
#'   Native code computes the selected cells on the original full grid.
#'   Spectral and pan values remain unchanged.
#' @param effective_quality_layout Quality order after explicit processing,
#'   independently "sdk" or "column_major". A stored read uses
#'   `quality_layout` for both copies and requires this argument at default.
#' @return A list with status (ok, unavailable or missing), slot, key, values,
#'   wavelengths, integer quality matrix when available, frame flags,
#'   channel descriptors, before and after metadata, selection and provenance.
#'   `quality` describes the returned image. `stored_quality` retains the
#'   original spatial selection when available on a matching grid, otherwise
#'   it is `NULL`. Provenance records `stored_quality_available` and
#'   `stored_quality_status` ("available", "missing_plane", "no_stored_image",
#'   "grid_mismatch" or "not_applicable"). A sensor-only recording can lack a
#'   stored cube. A missing plane for an existing cube is unresolved evidence.
#'   Matching dimensions alone do not prove spatial registration.
#'   Missing and unavailable results have NULL values. SDK failures propagate.
#' @export
cuvis_read_slot <- function(session, slot, key = "cube", rows = NULL, cols = NULL,
                            bands = NULL, mode = "stored", allow_recalib = FALSE,
                            quality_layout = "sdk", effective_quality_layout = "sdk") {
  .cuvis_decode_slot(session, slot, key, rows, cols, bands, mode, allow_recalib,
                     quality_layout, effective_quality_layout, NULL)
}

#' Create a reader for a sequence of physical slots
#'
#' The returned function accepts `slot`, `key`, `rows`, `cols` and `bands`
#' with the same defaults and result as [cuvis_read_slot()]. It keeps one
#' session and processing mode. Explicit processing loads the embedded
#' references once, on the first present measurement. Each call obtains a
#' fresh measurement. Failed reads discard the processing context.
#'
#' Use one reader per process while the SDK is initialized. Do not serialize
#' it or pass it to workers. This interface uses SDK quality order and never
#' recalibrates. Use [cuvis_read_slot()] for other policies. Retain the
#' original and effective flags when deciding whether to use the result.
#'
#' @param session An open [cuvis_session()].
#' @param mode Exact processing mode as in [cuvis_read_slot()].
#' @return A function for reading one physical slot at a time.
#' @examples
#' if (cuvis_available() && !is.null(cuvis_sample_data("test_mesu.cu3s"))) {
#'   cuvis_init()
#'   s <- cuvis_session(cuvis_sample_data("test_mesu.cu3s"))
#'   read <- cuvis_slot_reader(s)
#'   read(1L, rows = 1L, cols = 1L)$status
#' }
#' @export
cuvis_slot_reader <- function(session, mode = "stored") {
  .cuvis_check_class(session, "cuvis_session", "session")
  mode <- .cuvis_exact_choice(mode, c("stored", names(.proc_mode_lookup)), "mode")
  owner <- Sys.getpid()
  ctx <- NULL
  context <- function() {
    if (is.null(ctx)) {
      ctx <<- cuvis_processing_context(session, load_references = TRUE)
    }
    ctx
  }
  function(slot, key = "cube", rows = NULL, cols = NULL, bands = NULL) {
    if (!identical(owner, Sys.getpid()) || !cuvis_is_initialized()) {
      cli_abort("Use this reader only in the original active SDK process.")
    }
    complete <- FALSE
    on.exit(if (!complete) ctx <<- NULL)
    value <- .cuvis_decode_slot(session, slot, key, rows, cols, bands, mode,
                                FALSE, "sdk", "sdk", context)
    complete <- TRUE
    value
  }
}

.cuvis_decode_slot <- function(session, slot, key, rows, cols, bands, mode,
                               allow_recalib, quality_layout,
                               effective_quality_layout, context) {
  .cuvis_flag(allow_recalib, "allow_recalib")
  if (!is.character(mode) || length(mode) != 1L || !is.null(dim(mode)) ||
      !mode %in% c("stored", names(.proc_mode_lookup))) cli_abort("Unknown slot processing mode.")
  if (mode == "stored" && allow_recalib) cli_abort("Stored reads cannot recalibrate.")
  if (!is.character(key) || length(key) != 1L || !is.null(dim(key)) || is.na(key) || !nzchar(key)) {
    cli_abort("Supply one channel key.")
  }
  layout_ok <- function(x) {
    is.character(x) && length(x) == 1L && is.null(dim(x)) &&
      x %in% c("sdk", "column_major")
  }
  if (!layout_ok(quality_layout) || !layout_ok(effective_quality_layout) ||
      (mode == "stored" && effective_quality_layout != "sdk") ||
      (!key %in% c("cube", "pan") &&
       (quality_layout != "sdk" || effective_quality_layout != "sdk"))) {
    cli_abort("Invalid quality layout for this channel or processing mode.",
              class = "cuvis_error_quality")
  }
  # Validate the request before touching a measurement, even at a gap.
  .cuvis_indices(rows, "rows")
  .cuvis_indices(cols, "cols")
  .cuvis_indices(bands, "bands")
  m <- cuvis_get_measurement(session, slot, "all_frames")
  ans <- list(status = "missing", slot = as.integer(slot), key = key, values = NULL,
              wavelengths = NULL, quality = NULL, frame_flags = NA_integer_,
              before = NULL, after = NULL, channels = NULL, provenance = NULL,
              selection = list(rows = rows, cols = cols, bands = bands),
              stored_quality = NULL)
  if (is.null(m)) return(ans)
  ans$before <- cuvis_get_metadata(m)
  if (mode != "stored") {
    original <- .cuvis_channel_index(m)
    stored <- .cuvis_slot_plane(m, original, key, rows, cols, quality_layout)
    ctx <- if (is.null(context)) {
      cuvis_processing_context(session, load_references = TRUE)
    } else {
      context()
    }
    cuvis_reprocess(ctx, m, mode = mode, allow_recalib = allow_recalib)
  }
  md <- cuvis_get_metadata(m)
  ans$after <- md
  ans$frame_flags <- md$measurement_flags
  ch <- .cuvis_channel_index(m)
  ans$channels <- ch
  ans$provenance <- .cuvis_provenance(m, ch, mode, md, allow_recalib)
  if (mode == "stored") {
    stored <- .cuvis_slot_plane(m, ch, key, rows, cols, quality_layout)
  } else if (stored$status == "available" &&
             !identical(.cuvis_grid(original, key), .cuvis_grid(ch, key))) {
    stored <- list(status = "grid_mismatch")
  }
  ans["stored_quality"] <- list(stored$quality)
  ans$provenance$quality_layout <- quality_layout
  ans$provenance$effective_quality_layout <- if (mode == "stored") {
    quality_layout
  } else {
    effective_quality_layout
  }
  ans$provenance$stored_quality_status <- stored$status
  ans$provenance$stored_quality_available <- stored$status == "available"
  idx <- which(ch$key == key)
  if (!length(idx) || (length(idx) == 1L && ch$type[idx] == "image" && is.na(ch$bands[idx]))) {
    ans$status <- "unavailable"
    return(ans)
  }
  ans$values <- cuvis_read_channel(m, key, rows, cols, bands)
  ans["wavelengths"] <- list(attr(ans$values, "wavelengths"))
  effective <- if (mode == "stored") {
    stored
  } else {
    .cuvis_slot_plane(m, ch, key, rows, cols, effective_quality_layout)
  }
  for (plane in list(stored$quality, effective$quality)) {
    if (!is.null(plane) && !identical(dim(plane), dim(ans$values)[1:2])) {
      cli_abort("Quality plane is incompatible with the selected image.")
    }
  }
  ans["quality"] <- list(effective$quality)
  ans$status <- "ok"
  ans
}
