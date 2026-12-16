#' Get a Measurement from a Session
#'
#' Extracts a single measurement from a session file by index.
#'
#' @param session A cuvis_session object.
#' @param index Integer. 1-based measurement index.
#' @param item_type Character. Type of items to enumerate: `"no_gaps"`
#'   (default), `"all_frames"`, or `"references"`. Some SDK versions cannot
#'   index references beyond the frame count. Use [cuvis_get_reference()]
#'   to retrieve a particular reference directly.
#'
#' @return A `cuvis_measurement` S3 object, or `NULL` if no measurement
#'   exists at that index.
#' @examples
#' # Runs only where the proprietary Cubert CUVIS SDK and its sample data
#' # are installed; elsewhere cuvis_available() is FALSE and nothing happens.
#' if (cuvis_available() && !is.null(cuvis_sample_data("test_mesu.cu3s"))) {
#'   cuvis_init()
#'   session <- cuvis_session(cuvis_sample_data("test_mesu.cu3s"))
#'   mesu <- cuvis_get_measurement(session, 1)
#'   mesu
#' }
#' @export
cuvis_get_measurement <- function(session, index = 1L,
                                  item_type = "no_gaps") {
  .cuvis_check_class(session, "cuvis_session", "session")
  if (!is.numeric(index) || !is.null(dim(index)) || length(index) != 1L || !is.finite(index) ||
        index != floor(index)) {
    cli_abort("index must be one finite integer.")
  }
  itype <- .cuvis_item_type(item_type)
  count <- cuvis_session_count(session, item_type)
  if (index < 1L || index > count) {
    cli_abort("Index {index} out of range [1, {count}] for {item_type}.")
  }
  index <- as.integer(index)
  # Convert to 0-based for C
  handle <- .cuvis_sdk_call(.Call("rcuvis_session_get_mesu", session$handle,
                                  index - 1L, itype))
  if (is.null(handle)) {
    return(NULL)
  }
  structure(
    list(handle = handle, session_path = session$path, index = index, item_type = item_type),
    class = "cuvis_measurement"
  )
}

#' Get Measurement Metadata
#'
#' Returns metadata fields for a measurement including name, integration time,
#' serial number, processing mode, and more.
#'
#' @param measurement A cuvis_measurement object.
#' @return A named list with fields: `name`, `path`, `comment`,
#'   `integration_time` (ms), `averages`, `distance`, `serial_number`,
#'   `product_name`, `assembly`, `processing_mode` (integer),
#'   `capture_time` (ms since epoch), `measurement_flags` (unsigned word,
#'   stored as a double above the signed integer range),
#'   `factory_calibration` (ms since epoch), `session_info_name`,
#'   `session_info_session_no`, `session_info_sequence_no`,
#'   `processing_mode_at_capture`, and `measurement_frame_id` (decimal string).
#' @examples
#' # Runs only where the proprietary Cubert CUVIS SDK and its sample data
#' # are installed; elsewhere cuvis_available() is FALSE and nothing happens.
#' if (cuvis_available() && !is.null(cuvis_sample_data("test_mesu.cu3s"))) {
#'   cuvis_init()
#'   session <- cuvis_session(cuvis_sample_data("test_mesu.cu3s"))
#'   mesu <- cuvis_get_measurement(session, 1)
#'   str(cuvis_get_metadata(mesu))
#' }
#' @export
cuvis_get_metadata <- function(measurement) {
  .cuvis_check_class(measurement, "cuvis_measurement", "measurement")
  .cuvis_sdk_call(.Call("rcuvis_mesu_get_metadata", measurement$handle))
}

#' @export
print.cuvis_measurement <- function(x, ...) {
  cli_h3("CUVIS Measurement {.cls cuvis_measurement}")
  md <- .cuvis_metadata_or_note(x)
  if (is.null(md)) {
    return(invisible(x))
  }
  mode_name <- .get_proc_mode_name(md$processing_mode)
  cli_text("Name: {md$name}")
  cli_text("Integration time: {md$integration_time} ms")
  cli_text("Processing mode: {mode_name}")
  cli_text("Serial number: {md$serial_number}")
  invisible(x)
}

#' @export
summary.cuvis_measurement <- function(object, ...) {
  cli_h3("CUVIS Measurement Summary")
  md <- .cuvis_metadata_or_note(object)
  if (is.null(md)) {
    return(invisible(object))
  }
  mode_name <- .get_proc_mode_name(md$processing_mode)
  cli_text("Name: {md$name}")
  cli_text("Path: {.path {md$path}}")
  cli_text("Comment: {md$comment}")
  cli_text("Integration time: {md$integration_time} ms")
  cli_text("Averages: {md$averages}")
  cli_text("Processing mode: {mode_name}")
  cli_text("Product: {md$product_name}")
  cli_text("Serial: {md$serial_number}")
  cli_text("Assembly: {md$assembly}")
  invisible(object)
}

# Metadata for the print and summary methods. Printing must not fail when the
# SDK can no longer answer (for example after cuvis_shutdown()), so the reason
# is shown instead and NULL is returned.
.cuvis_metadata_or_note <- function(measurement) {
  tryCatch(
    cuvis_get_metadata(measurement),
    error = function(e) {
      reason <- conditionMessage(e)
      cli_text("Metadata unavailable: {reason}")
      NULL
    }
  )
}
