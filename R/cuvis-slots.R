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

.cuvis_slot_row <- function(session, i, sha) {
  row <- data.frame(slot = i, source_sha256 = sha, status = "missing",
    error_class = NA_character_, compressed_index = NA_integer_,
    sdk_frame_id = NA_character_, sensor_frame_id = NA_character_,
    source_sequence = NA_real_, capture_time_ms = NA_real_, readout_time_ms = NA_real_,
    integration_time_ms = NA_real_, gain = NA_real_, temperature = NA_real_,
    frame_flags = NA_integer_, processing_mode = NA_integer_,
    capture_mode = NA_integer_, wavelength_sha256 = NA_character_)
  row$channels <- I(list(NULL))
  if (is.na(i)) return(row)
  tryCatch({
    m <- cuvis_get_measurement(session, i, "all_frames")
    if (is.null(m)) return(row)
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
      row$temperature <- sensor$temperature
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
  if (!length(u)) {
    # Build an empty schema without requesting a measurement.
    return(.cuvis_slot_row(session, NA_integer_, sha)[0, , drop = FALSE])
  }
  result <- lapply(u, function(i) {
    x <- .cuvis_slot_row(session, i, sha)
    invisible(gc())
    x
  })
  x <- do.call(rbind, result)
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

#' Read a Physical Slot Without Implicit Reprocessing
#'
#' Fetches a fresh measurement, leaving previously returned measurements
#' untouched. Explicit modes process this fresh handle. Native stored values
#' retain their encoding. The caller must qualify units before scaling them.
#' Frame flags, cube quality bits and pan quality bits have separate meanings.
#' Reference link fingerprints alone do not prove effective calibration.
#'
#' @inheritParams cuvis_read_channel
#' @param session An open [cuvis_session()].
#' @param slot One-based original physical slot, including gaps.
#' @param mode Exact processing mode from [cuvis_reprocess()] or "stored".
#' @param allow_recalib Permit recalibration only during explicit processing.
#' @return A list with status (ok, unavailable or missing), slot, key, values,
#'   wavelengths, integer quality matrix when available, frame flags,
#'   channel descriptors, before and after metadata, selection and provenance.
#'   Missing and unavailable results have NULL values. SDK failures propagate.
#' @export
cuvis_read_slot <- function(session, slot, key = "cube", rows = NULL, cols = NULL,
                            bands = NULL, mode = "stored", allow_recalib = FALSE) {
  .cuvis_flag(allow_recalib, "allow_recalib")
  if (!is.character(mode) || length(mode) != 1L ||
      !mode %in% c("stored", names(.proc_mode_lookup))) cli_abort("Unknown slot processing mode.")
  if (mode == "stored" && allow_recalib) cli_abort("Stored reads cannot recalibrate.")
  if (!is.character(key) || length(key) != 1L || is.na(key) || !nzchar(key)) {
    cli_abort("Supply one channel key.")
  }
  m <- cuvis_get_measurement(session, slot, "all_frames")
  ans <- list(status = "missing", slot = as.integer(slot), key = key, values = NULL,
              wavelengths = NULL, quality = NULL, frame_flags = NA_integer_,
              before = NULL, after = NULL, channels = NULL, provenance = NULL,
              selection = list(rows = rows, cols = cols, bands = bands))
  if (is.null(m)) return(ans)
  ans$before <- cuvis_get_metadata(m)
  if (mode != "stored") {
    ctx <- cuvis_processing_context(session, load_references = TRUE)
    cuvis_reprocess(ctx, m, mode = mode, allow_recalib = allow_recalib)
  }
  md <- cuvis_get_metadata(m)
  ans$after <- md
  ans$frame_flags <- md$measurement_flags
  ch <- .cuvis_channel_index(m)
  ans$channels <- ch
  ans$provenance <- .cuvis_provenance(m, ch, mode, md, allow_recalib)
  idx <- which(ch$key == key)
  if (!length(idx) || (length(idx) == 1L && ch$type[idx] == "image" && is.na(ch$bands[idx]))) {
    ans$status <- "unavailable"
    return(ans)
  }
  ans$values <- cuvis_read_channel(m, key, rows, cols, bands)
  ans["wavelengths"] <- list(attr(ans$values, "wavelengths"))
  quality_key <- switch(key, cube = "cube_info_layer", pan = "pan_info_layer", NULL)
  if (length(quality_key) && quality_key %in% ch$key) {
    q <- cuvis_read_channel(m, quality_key, rows, cols)
    if (!identical(dim(q), c(dim(ans$values)[1:2], 1L)) ||
        any(!is.finite(q) | q < 0 | q > .Machine$integer.max | q != floor(q))) {
      cli_abort("Quality plane is incompatible with the selected image.")
    }
    ans$quality <- matrix(as.integer(q), nrow(q), ncol(q))
  }
  ans$status <- "ok"
  ans
}
