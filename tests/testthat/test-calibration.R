test_that("a capability probe requires exact modes and a measured object", {
  m <- structure(list(handle = NULL), class = "cuvis_measurement")
  ctx <- structure(list(handle = NULL), class = "cuvis_processing_context")
  expect_error(cuvis_can_process(NULL, m), "cuvis_processing_context")
  expect_error(cuvis_can_process(ctx, 1), "cuvis_measurement")
  for (x in list(NULL, "", "ref", 2L, "unknown", NA_character_,
                 c("raw", "preview"), matrix("raw"))) {
    expect_error(cuvis_can_process(ctx, m, x), class = "cuvis_error_mode")
  }
  expect_error(cuvis_can_process(ctx, m, "raw", NA), "TRUE or FALSE")
  for (x in list(character(), "ref", c("raw", "raw"), NA_character_)) {
    expect_error(cuvis_calibration_audit(NULL, modes = x),
                 class = "cuvis_error_mode")
  }
  path <- withr::local_tempfile(fileext = ".cu3s")
  writeLines("dummy", path)
  expect_error(cuvis_snapshot(path), class = "cuvis_error_bad_argument")
  expect_error(cuvis_snapshot(tempdir()), class = "cuvis_error_bad_argument")
})

test_that("a stored reference can differ from its explicit context copy", {
  local_mocked_bindings(
    cuvis_get_reference = function(session, type) type,
    .cuvis_context_ref = function(ctx, type) paste0(type, "_loaded"),
    .cuvis_ref_info = function(m, verify_content) {
      data.frame(
        frame_flags = as.integer(endsWith(m, "_loaded")),
        integration_time_ms = 25, sensor_integration_ms = 25,
        temperature = 30, gain = 1, averages = 3, capture_time_ms = 1,
        factory_calibration = 2, device_sha256 = "device",
        calibration_sha256 = "cal", content_sha256 = m,
        quality_sha256 = m, quality_cells = 4,
        quality_excluded = 1, quality_unknown = 0
      )
    }
  )
  refs <- .cuvis_ref_pair(NULL, NULL, "white", TRUE)
  frame <- data.frame(
    slot = 1L, temperature = 38, device_sha256 = "device",
    factory_calibration = 2, calibration_sha256 = "cal",
    integration_time_ms = 25, sensor_integration_ms = 24
  )
  r <- .cuvis_ref_compare(frame, refs, c(white_ref = "hash"))
  expect_true(r$linked)
  expect_true(r$same_calibration)
  expect_true(r$same_factory)
  expect_true(r$integration_match)
  expect_false(r$sensor_integration_match)
  expect_equal(r$temperature_delta, 8)
  expect_false(r$identity_match)
  expect_false(r$content_match)
  expect_false(r$quality_match)
  expect_equal(r$reference_flags, 0)
  expect_equal(r$context_flags, 1)
  frame$temperature <- NA_real_
  frame$factory_calibration <- 0
  refs$content_sha256 <- NA_character_
  r <- .cuvis_ref_compare(frame, refs, character())
  expect_false(r$linked)
  expect_true(is.na(r$content_match))
  expect_true(is.na(r$temperature_delta))
  expect_true(is.na(r$same_factory))
})

test_that("audits retain original slot order and never promote calibration", {
  path <- withr::local_tempfile()
  writeLines("fixture", path)
  s <- list(path = path)
  local_mocked_bindings(
    cuvis_session_info = function(x) list(slots = 3L, references = 0L),
    cuvis_processing_context = function(session, load_references) load_references,
    cuvis_get_reference = function(...) NULL,
    .cuvis_context_ref = function(...) NULL,
    .cuvis_calibration_sha = function(x) "cal",
    cuvis_version = function() "mock",
    .cuvis_binary_sha = function() "sdk",
    .cuvis_settings_sha = function() "settings",
    cuvis_get_measurement = function(session, slot, kind) if (slot != 2L) slot,
    cuvis_channels = function(m) data.frame(key = "dark_ref"),
    cuvis_read_channel = function(...) "link",
    .cuvis_capture = function(m) {
      data.frame(
        capture_capabilities = 33554432, device_sha256 = "device",
        calibration_sha256 = "cal", integration_time_ms = 25,
        factory_calibration = 1, temperature = 38, sensor_integration_ms = 25
      )
    },
    cuvis_can_process = function(ctx, m, mode) ctx,
    cuvis_reprocess = function(...) fail("unexpected processing")
  )
  z <- cuvis_calibration_audit(s, c(3, 1, 2, 1), modes = "raw")
  expect_identical(z$acquisition$slot, c(3L, 1L, 2L, 1L))
  expect_identical(z$acquisition$status, c("ok", "ok", "missing", "ok"))
  expect_true(z$acquisition$white_dark_required[1])
  expect_true(all(z$capabilities$capable))
  expect_false(any(z$capabilities$implicit_capable))
  expect_equal(nrow(z$references), 15)
  expect_equal(sum(z$references$linked), 3)
  expect_false(any(z$references$session_available))
  expect_false(z$provenance$effective_references_verified)
  expect_false(z$provenance$calibration_verified)
  expect_equal(cuvis_calibration_audit(s, 2)$acquisition$status, "missing")
  expect_error(cuvis_calibration_audit(s, 4), "range")
  expect_error(cuvis_calibration_audit(s, 1, source_sha256 = "bad"),
               class = "cuvis_error_checksum")
})

test_that("real SDK capability queries leave stored measurement flags intact", {
  skip_if_no_sample_data()
  s <- cuvis_sample_session()
  m <- cuvis_get_measurement(s, 1)
  before <- cuvis_get_metadata(m)
  result <- cuvis_can_process(cuvis_processing_context(s), m, "raw")
  expect_type(result, "logical")
  expect_length(result, 1L)
  expect_identical(cuvis_get_metadata(m), before)
  z <- cuvis_calibration_audit(s, slots = 1L, modes = "raw")
  expect_identical(z$capabilities$capable, result)
  expect_false(z$provenance$calibration_verified)
  expect_false(any(z$references$identity_match %in% TRUE))
})

test_that("stored and processed quality orders are independent", {
  for (layout in list("c", NA_character_, "transpose", c("sdk", "sdk"))) {
    expect_error(cuvis_read_slot(NULL, 1, quality_layout = layout),
                 class = "cuvis_error_quality")
  }
  expect_error(cuvis_read_slot(NULL, 1, effective_quality_layout = "column_major"),
               class = "cuvis_error_quality")
  expect_error(cuvis_read_slot(NULL, 1, "cube_info_layer",
                               quality_layout = "column_major"),
               class = "cuvis_error_quality")
  local_mocked_bindings(
    cuvis_get_measurement = function(...) new.env(),
    cuvis_get_metadata = function(m) list(measurement_flags = 0L),
    cuvis_processing_context = function(...) list(),
    cuvis_reprocess = function(ctx, m, ...) m$processed <- TRUE,
    .cuvis_channel_index = function(m) {
      data.frame(key = c("cube", "cube_info_layer"), type = "image",
                 width = 3L, height = 2L, bands = 1L)
    },
    .cuvis_provenance = function(...) list(),
    cuvis_read_channel = function(m, key, ...) {
      array(if (key == "cube") 100 else 3, c(1L, 1L, 1L))
    },
    .cuvis_aligned_quality = function(m, ...) array(4, c(1L, 1L, 1L))
  )
  stored <- cuvis_read_slot(NULL, 1L, rows = 2L, cols = 1L,
                            quality_layout = "column_major")
  a <- cuvis_read_slot(NULL, 1L, rows = 2L, cols = 1L, mode = "raw",
                       quality_layout = "column_major")
  b <- cuvis_read_slot(NULL, 1L, rows = 2L, cols = 1L, mode = "raw",
                       effective_quality_layout = "column_major")
  expect_identical(stored$quality, matrix(4L))
  expect_identical(stored$stored_quality, stored$quality)
  expect_identical(stored$provenance$effective_quality_layout, "column_major")
  expect_identical(a$provenance$quality_layout, "column_major")
  expect_identical(a$provenance$effective_quality_layout, "sdk")
  expect_identical(a$stored_quality, matrix(4L))
  expect_identical(a$quality, matrix(3L))
  expect_identical(b$stored_quality, matrix(3L))
  expect_identical(b$quality, matrix(4L))
  expect_identical(b$values, a$values)
})
