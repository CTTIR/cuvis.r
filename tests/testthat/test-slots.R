test_that("slot identity survives gaps, duplicate identifiers and reordered subsets", {
  path <- withr::local_tempfile()
  writeLines("fixture", path)
  session <- list(path = path)
  local_mocked_bindings(
    cuvis_session_info = function(session) list(slots = 4L, frames = 3L),
    cuvis_get_measurement = function(session, i, item_type) {
      stopifnot(item_type == "all_frames")
      if (i != 2L) i
    },
    cuvis_get_metadata = function(i) list(measurement_frame_id = "0",
      session_info_sequence_no = 3L + i, capture_time = i * 1000, integration_time = 30,
      measurement_flags = 2L, processing_mode = 2L, processing_mode_at_capture = 5L),
    .cuvis_channel_index = function(m) data.frame(key = "text", type = "string"))
  d <- cuvis_slot_index(session, slots = c(4, 2, 1, 3, 4))
  expect_identical(d$compressed_index, c(3L, NA_integer_, 1L, 2L, 3L))
  expect_identical(d$sdk_frame_id, c("0", NA, "0", "0", "0"))
  expect_identical(d$status[2], "missing")
  expect_true(is.na(cuvis_slot_index(session, slots = 3)$compressed_index))
  expect_equal(nrow(cuvis_slot_index(session, slots = integer())), 0L)
  expect_error(cuvis_slot_index(session, slots = 5), "range")
  expect_error(cuvis_slot_index(session, "wrong"), class = "cuvis_error_checksum")
  local_mocked_bindings(cuvis_get_measurement = function(...) stop("decode"))
  expect_identical(cuvis_slot_index(session, slots = 1)$status, "error")
})

test_that("stored slot reading retains native counts and quality and never processes", {
  local_mocked_bindings(
    cuvis_get_measurement = function(session, i, type) if (i == 1) i,
    cuvis_get_metadata = function(i) list(measurement_flags = 80L),
    .cuvis_channel_index = function(m) data.frame(key = c("cube", "cube_info_layer"),
                                                type = "image", bands = 1L),
    .cuvis_provenance = function(...) list(),
    cuvis_read_channel = function(m, key, ...) array(if (key == "cube") 5000 else 24, c(1,1,1)),
    cuvis_reprocess = function(...) stop("unexpected processing"))
  x <- cuvis_read_slot(NULL, 1)
  expect_identical(x$quality, matrix(24L))
  expect_equal(x$frame_flags, 80)
  expect_equal(x$values[1], 5000)
  expect_identical(cuvis_read_slot(NULL, 1, "pan")$status, "unavailable")
  expect_identical(cuvis_read_slot(NULL, 2)$status, "missing")
  expect_error(cuvis_read_slot(NULL, 1, allow_recalib = TRUE), "recalibrate")
  expect_error(cuvis_read_slot(NULL, 1, mode = "ref"), "Unknown")
})

test_that("invalid selectors fail before gap or SDK lookup", {
  local_mocked_bindings(cuvis_get_measurement = function(...) fail("unexpected SDK read"))
  expect_error(cuvis_read_slot(NULL, 1, rows = 0), "positive")
  expect_error(cuvis_read_slot(NULL, 1, cols = NA_real_), "positive")
  expect_error(cuvis_read_slot(NULL, 1, bands = matrix(1)), "positive")
  expect_error(cuvis_read_slot(NULL, 1, mode = matrix("stored")), "Unknown")
  expect_error(cuvis_read_slot(NULL, 1, key = matrix("cube")), "key")
})

test_that("the slot index respects the SDK temperature sentinel", {
  expect_identical(.cuvis_temperature(0), NA_real_)
  expect_identical(.cuvis_temperature(-1), -1)
  expect_identical(.cuvis_temperature(NA_real_), NA_real_)
  expect_identical(.cuvis_temperature(23), 23)
})

test_that("sparse sessions preserve physical positions and never invent measurements", {
  path <- withr::local_tempfile()
  writeLines("sparse", path)
  session <- list(path = path)
  n <- 8192L
  present <- c(1L, 4097L, n)
  calls <- 0L
  local_mocked_bindings(
    cuvis_session_info = function(session) list(slots = n, frames = length(present)),
    cuvis_get_measurement = function(session, i, item_type) {
      calls <<- calls + 1L
      if (i %in% present) i
    },
    cuvis_get_metadata = function(i) list(measurement_frame_id = as.character(i),
      session_info_sequence_no = i, capture_time = i * 10, integration_time = 3,
      measurement_flags = 2^31, processing_mode = 2L, processing_mode_at_capture = 5L),
    .cuvis_channel_index = function(m) data.frame(key = "text", type = "string"))
  d <- cuvis_slot_index(session)
  expect_identical(calls, n)
  expect_identical(d$slot, seq_len(n))
  expect_identical(which(d$status == "ok"), present)
  expect_identical(d$compressed_index[present], seq_along(present))
  expect_identical(d$frame_flags[present], rep(2^31, 3))
  expect_identical(d$channels[[4097L]]$key, "text")
  expect_true(all(vapply(d$channels[-present], is.null, logical(1))))
  missing <- cuvis_slot_index(session, slots = c(5, 6, 5))
  expect_identical(missing$status, rep("missing", 3))
  expect_true(all(is.na(missing$compressed_index)))
  expect_identical(calls, n + 2L)
})
