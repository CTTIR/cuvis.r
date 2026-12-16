#' Ask the SDK whether it can process a measurement
#'
#' This read-only query combines camera calibration, intrinsic measurement
#' references and explicit context references. It does not change processing
#' settings. Capability is independent of reference quality and may differ
#' from the stricter reference requirements of [cuvis_reprocess()].
#'
#' @inheritParams cuvis_reprocess
#' @return A scalar logical. SDK errors propagate.
#' @export
cuvis_can_process <- function(ctx, measurement, mode = "reflectance",
                              allow_recalib = FALSE) {
  .cuvis_check_class(ctx, "cuvis_processing_context", "ctx")
  .cuvis_check_class(measurement, "cuvis_measurement", "measurement")
  .cuvis_flag(allow_recalib, "allow_recalib")
  if (!is.character(mode) || length(mode) != 1L ||
        !is.null(dim(mode)) || !mode %in% names(.proc_mode_lookup)) {
    cli_abort("Supply one exact processing mode.", class = "cuvis_error_mode")
  }
  .cuvis_sdk_call(.Call(
    "rcuvis_proc_capable", ctx$handle, measurement$handle,
    .proc_mode_lookup[[mode]], allow_recalib
  ))
}

.cuvis_context_ref <- function(ctx, type) {
  if (!cuvis_has_reference(ctx, type)) return(NULL)
  h <- .cuvis_sdk_call(.Call(
    "rcuvis_proc_reference", ctx$handle, .ref_type_lookup[[type]]
  ))
  if (is.null(h)) {
    cli_abort("The SDK could not read its explicit {.val {type}} reference.",
              class = "cuvis_error_reference")
  }
  structure(list(handle = h, item_type = "references", reference_type = type),
            class = "cuvis_measurement")
}

.cuvis_calibration_sha <- function(x) {
  value <- .cuvis_sdk_call(.Call(
    "rcuvis_calibration_id", x$handle, inherits(x, "cuvis_processing_context")
  ))
  if (is.na(value) || !nzchar(value)) NA_character_ else .cuvis_sha(value)
}

.cuvis_capture <- function(m) {
  md <- cuvis_get_metadata(m)
  ch <- cuvis_channels(m)
  info <- if (any(ch$key == "IMAGE_info" & ch$type == "sensor")) {
    cuvis_read_channel(m, "IMAGE_info")
  } else {
    list(temperature = NA_real_, gain = NA_real_, integration_time = NA_real_)
  }
  device <- if (is.na(md$serial_number) || !nzchar(trimws(md$serial_number))) {
    NA_character_
  } else {
    .cuvis_sha(c(md$product_name, md$serial_number))
  }
  # The SDK documents zero as "not applicable" for sensor temperature.
  temp <- info$temperature
  if (!is.finite(temp) || temp == 0) temp <- NA_real_
  data.frame(
    frame_flags = md$measurement_flags, mode = md$processing_mode,
    integration_time_ms = md$integration_time,
    sensor_integration_ms = info$integration_time,
    temperature = temp, gain = info$gain, averages = md$averages,
    capture_time_ms = md$capture_time, distance = md$distance,
    factory_calibration = md$factory_calibration, device_sha256 = device,
    calibration_sha256 = .cuvis_calibration_sha(m),
    capture_capabilities = .cuvis_sdk_call(.Call(
      "rcuvis_capture_capabilities", m$handle
    )),
    stringsAsFactors = FALSE
  )
}

.cuvis_ref_content <- function(m) {
  ch <- .cuvis_channel_index(m)
  at <- which(ch$key %in% c("cube", "SpRadCal", "SpRadCal2") &
                ch$type == "image" & !is.na(ch$bands))
  if (!length(at)) return(NA_character_)
  at <- at[order(ch$key[at])]
  # Hash fixed row blocks so a full reference never needs an R cube copy.
  hashes <- lapply(at, function(i) {
    h <- ch$height[i]
    pieces <- vapply(seq.int(1L, h, by = 16L), function(first) {
      rows <- seq.int(first, min(h, first + 15L))
      .cuvis_sha(cuvis_read_channel(m, ch$key[i], rows = rows))
    }, character(1))
    list(key = ch$key[i], format = ch$format[i], pieces = pieces)
  })
  .cuvis_sha(hashes)
}

.cuvis_ref_info <- function(m, verify_content) {
  if (is.null(m)) return(NULL)
  d <- .cuvis_capture(m)
  d$content_sha256 <- if (verify_content) .cuvis_ref_content(m) else NA_character_
  d$quality_sha256 <- NA_character_
  d$quality_cells <- d$quality_excluded <- d$quality_unknown <- NA_real_
  ch <- .cuvis_channel_index(m)
  if (any(ch$key == "cube" & !is.na(ch$bands))) {
    q <- .cuvis_slot_plane(m, ch, "cube", NULL, NULL)$quality
    if (!is.null(q)) {
      ok <- cuvis_quality(0L, q)$pixel_eligible
      d$quality_sha256 <- .cuvis_sha(q)
      d$quality_cells <- length(q)
      d$quality_excluded <- sum(!ok, na.rm = TRUE)
      d$quality_unknown <- sum(is.na(ok))
    }
  }
  d
}

.cuvis_ref_pair <- function(session, ctx, type, verify_content) {
  a <- .cuvis_ref_info(cuvis_get_reference(session, type), verify_content)
  b <- .cuvis_ref_info(.cuvis_context_ref(ctx, type), verify_content)
  get_field <- function(x, key, absent = NA_real_) {
    if (is.null(x)) absent else x[[key]]
  }
  data.frame(
    type = type, session_available = !is.null(a), context_available = !is.null(b),
    reference_flags = get_field(a, "frame_flags"),
    quality_sha256 = get_field(a, "quality_sha256", NA_character_),
    context_quality_sha256 = get_field(b, "quality_sha256", NA_character_),
    quality_cells = get_field(a, "quality_cells"),
    quality_excluded = get_field(a, "quality_excluded"),
    quality_unknown = get_field(a, "quality_unknown"),
    context_quality_cells = get_field(b, "quality_cells"),
    context_quality_excluded = get_field(b, "quality_excluded"),
    context_quality_unknown = get_field(b, "quality_unknown"),
    context_temperature = get_field(b, "temperature"),
    context_integration_time_ms = get_field(b, "integration_time_ms"),
    context_flags = get_field(b, "frame_flags"),
    integration_time_ms = get_field(a, "integration_time_ms"),
    sensor_integration_ms = get_field(a, "sensor_integration_ms"),
    temperature = get_field(a, "temperature"), gain = get_field(a, "gain"),
    averages = get_field(a, "averages"),
    capture_time_ms = get_field(a, "capture_time_ms"),
    factory_calibration = get_field(a, "factory_calibration"),
    device_sha256 = get_field(a, "device_sha256", NA_character_),
    calibration_sha256 = get_field(a, "calibration_sha256", NA_character_),
    context_calibration_sha256 = get_field(b, "calibration_sha256", NA_character_),
    session_sha256 = if (is.null(a)) NA_character_ else .cuvis_sha(a),
    context_sha256 = if (is.null(b)) NA_character_ else .cuvis_sha(b),
    content_sha256 = get_field(a, "content_sha256", NA_character_),
    context_content_sha256 = get_field(b, "content_sha256", NA_character_),
    stringsAsFactors = FALSE
  )
}

.cuvis_ref_compare <- function(frame, refs, links) {
  same <- function(x, y) ifelse(x > 0 & y > 0, x == y, NA)
  keys <- c(dark = "dark_ref", white = "white_ref", white_dark = "white_dark_ref",
            sprad = "spradcalib_ref", distance = "distancecalib_ref")
  refs$slot <- frame$slot
  refs$link_sha256 <- unname(links[keys[refs$type]])
  refs$linked <- !is.na(refs$link_sha256)
  refs$same_device <- refs$device_sha256 == frame$device_sha256
  refs$same_factory <- same(refs$factory_calibration, frame$factory_calibration)
  refs$same_calibration <- refs$calibration_sha256 == frame$calibration_sha256
  refs$integration_match <- same(refs$integration_time_ms, frame$integration_time_ms)
  refs$sensor_integration_match <- same(refs$sensor_integration_ms, frame$sensor_integration_ms)
  refs$temperature_delta <- frame$temperature - refs$temperature
  refs$quality_match <- refs$quality_sha256 == refs$context_quality_sha256
  refs$content_match <- refs$content_sha256 == refs$context_content_sha256
  refs$identity_match <- refs$session_sha256 == refs$context_sha256 &
    refs$content_match & refs$calibration_sha256 == refs$context_calibration_sha256
  refs
}

.cuvis_calibration_frame <- function(session, slot, modes, ctx, implicit, refs) {
  m <- cuvis_get_measurement(session, slot, "all_frames")
  if (is.null(m)) return(NULL)
  frame <- cbind(data.frame(slot = slot, status = "ok"), .cuvis_capture(m))
  frame$white_dark_required <- (frame$capture_capabilities %/% 33554432) %% 2 == 1
  keys <- cuvis_channels(m)$key
  links <- vapply(sort(keys[endsWith(keys, "_ref")]), function(k) {
    v <- cuvis_read_channel(m, k)
    if (!is.character(v) || length(v) != 1L || is.na(v) || !nzchar(v)) {
      return(NA_character_)
    }
    .cuvis_sha(v)
  }, character(1))
  frame$links_sha256 <- .cuvis_sha(links)
  check <- function(context) {
    vapply(modes, function(mode) {
      cuvis_can_process(context, m, mode)
    }, logical(1), USE.NAMES = FALSE)
  }
  caps <- data.frame(
    slot = slot, mode = modes, capable = check(ctx),
    implicit_capable = check(implicit)
  )
  list(acquisition = frame, references = .cuvis_ref_compare(frame, refs, links),
       capabilities = caps)
}

#' Audit acquisition settings, recorded references and processing capability
#'
#' Read evidence from a single open session. This function never installs
#' alternative references or processes a frame. Original measurement links
#' and the SDK context are examined independently. All processing probes
#' disallow recalibration.
#'
#' @inheritParams cuvis_slot_index
#' @param modes Exact, distinct processing mode names as in [cuvis_reprocess()].
#' @param verify_content Compare decoded cube and spectral calibration channels
#'   in 16-row blocks. This requires extra SDK reads.
#' @return A list with `acquisition`, `references` and `capabilities` data
#'   frames and a `provenance` list. Missing slots are retained in acquisition
#'   only. SDK errors propagate. Absent evidence stays missing.
#' @details
#' `acquisition` retains original frame flags and capture capabilities.
#' `references` compares each typed session reference to the frame, and the
#' session reference to the explicit one read from the processing context.
#' `temperature_delta` subtracts the reference reading from the frame reading.
#' Zero sensor temperature means unavailable. Exposure comparisons are exact.
#' `identity_match` requires matching capture metadata, calibration ID and
#' decoded content. Without content verification a positive match is unknown.
#' Quality counts cover the complete reference cube grid. Exclusions and
#' unresolved pixels are counted separately for each reference copy.
#' `quality_match` compares the original and context quality matrices.
#' A reference link records a string, without resolving that path.
#'
#' `capabilities` compares the SDK response with session references loaded
#' (`capable`) and with automatic loading disabled (`implicit_capable`).
#' Intrinsic references can still be available in the second context.
#' The SDK does not expose a complete trace of the internal calculation.
#' `provenance` identifies the source, runtime, settings and context.
#' Equal fingerprints cannot establish suitability or calibration accuracy.
#' Evaluate the original and effective pixel and frame flags separately with
#' [cuvis_quality()]. Capability alone never approves quantitative use.
#' @examples
#' \dontrun{
#' cuvis_init()
#' s <- cuvis_session("session.cu3s")
#' audit <- cuvis_calibration_audit(s, slots = 1L, verify_content = TRUE)
#' audit$references
#' audit$capabilities
#' cuvis_shutdown()
#' }
#' @export
cuvis_calibration_audit <- function(
    session, slots = NULL,
    modes = c("raw", "dark_subtract", "reflectance", "spectral_radiance"),
    verify_content = FALSE, source_sha256 = NULL) {
  .cuvis_flag(verify_content, "verify_content")
  if (!is.character(modes) || !length(modes) || !is.null(dim(modes)) ||
        anyDuplicated(modes) || !all(modes %in% names(.proc_mode_lookup))) {
    cli_abort("Supply distinct, exact mode names.", class = "cuvis_error_mode")
  }
  info <- cuvis_session_info(session)
  if (is.null(slots)) slots <- seq_len(info$slots)
  slots <- .cuvis_indices(slots, "slots")
  if (any(slots > info$slots)) cli_abort("Physical slot out of range.")
  sha <- .cuvis_file_sha(session$path)
  if (!is.null(source_sha256) && !identical(tolower(source_sha256), sha)) {
    cli_abort("Source SHA-256 mismatch.", class = c("cuvis_error_checksum", "cuvis_error"))
  }
  ctx <- cuvis_processing_context(session, TRUE)
  implicit <- cuvis_processing_context(session, FALSE)
  refs <- do.call(rbind, lapply(names(.ref_type_lookup), function(type) {
    .cuvis_ref_pair(session, ctx, type, verify_content)
  }))
  provenance <- list(
    source_sha256 = sha, sdk = cuvis_version(), sdk_sha256 = .cuvis_binary_sha(),
    settings_sha256 = .cuvis_settings_sha(), reference_count = info$references,
    context_calibration_sha256 = .cuvis_calibration_sha(ctx),
    session_reference_sha256 = .cuvis_sha(refs[c("type", "session_sha256")]),
    context_reference_sha256 = .cuvis_sha(refs[c("type", "context_sha256")]),
    content_checked = verify_content, allow_recalib = FALSE,
    effective_references_verified = FALSE, calibration_verified = FALSE
  )
  u <- unique(slots)
  results <- lapply(u, function(slot) {
    ans <- .cuvis_calibration_frame(session, slot, modes, ctx, implicit, refs)
    invisible(gc())
    ans
  })
  results <- results[match(slots, u)]
  collect <- function(key) {
    x <- do.call(rbind, lapply(results, function(d) d[[key]]))
    if (is.null(x)) return(data.frame())
    rownames(x) <- NULL
    x
  }
  acq <- collect("acquisition")
  acq <- acq[match(slots, acq$slot), , drop = FALSE]
  acq$slot <- slots
  acq$status <- ifelse(vapply(results, is.null, logical(1)), "missing", "ok")
  if (!"calibration_sha256" %in% names(acq)) acq$calibration_sha256 <- NA_character_
  acq$context_calibration_match <- acq$calibration_sha256 ==
    provenance$context_calibration_sha256
  rownames(acq) <- NULL
  list(acquisition = acq, references = collect("references"),
       capabilities = collect("capabilities"), provenance = provenance)
}

#' Open a single measurement or reference file
#'
#' Opens a standalone `.cu3` file with the SDK measurement loader. Keep
#' any companion fragments in their original directory under their original
#' names. This operation does not assign a reference role or reprocess data.
#'
#' @param path Local path to one `.cu3` file.
#' @return A `cuvis_measurement` for [cuvis_get_metadata()],
#'   [cuvis_channels()] or [cuvis_read_channel()]. For a `.cu3s` recording
#'   use [cuvis_session()].
#' @export
cuvis_snapshot <- function(path) {
  path <- .cuvis_path(path, "path")
  if (!file.exists(path) || dir.exists(path) ||
        !grepl("[.]cu3$", path, ignore.case = TRUE)) {
    cli_abort("Supply a local .cu3 measurement file.",
              class = "cuvis_error_bad_argument")
  }
  path <- normalizePath(path, mustWork = TRUE)
  h <- .cuvis_sdk_call(.Call("rcuvis_snapshot_load", path))
  structure(list(handle = h, source_path = path, item_type = "snapshot"),
            class = "cuvis_measurement")
}
