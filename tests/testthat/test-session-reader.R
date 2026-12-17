test_that("a slot reader isolates contexts, preserves gaps and recovers after failure", {
  s <- structure(list(path = "example"), class = "cuvis_session")
  loads <- 0L
  active <- TRUE
  local_mocked_bindings(
    cuvis_is_initialized = function() active,
    cuvis_get_measurement = function(session, i, type) if (i != 2L) i,
    cuvis_get_metadata = function(i) list(measurement_flags = 80L),
    .cuvis_channel_index = function(m) {
      data.frame(key = "cube", type = "image", height = 1L, width = 1L,
                 bands = 1L)
    },
    .cuvis_provenance = function(...) list(),
    cuvis_read_channel = function(m, ...) array(m, c(1L, 1L, 1L)),
    cuvis_processing_context = function(base, load_references) {
      expect_identical(base, s)
      expect_true(load_references)
      loads <<- loads + 1L
      loads
    },
    cuvis_reprocess = function(ctx, m, mode, allow_recalib) {
      expect_identical(mode, "reflectance")
      expect_false(allow_recalib)
      expect_identical(ctx, loads)
      if (m == 4L) cli::cli_abort("failure", class = "cuvis_test_error")
    }
  )
  expect_error(cuvis_slot_reader(NULL))
  expect_error(cuvis_slot_reader(s, "ref"))
  read <- cuvis_slot_reader(s, "reflectance")
  expect_identical(read(2L)$status, "missing")
  expect_identical(cuvis_slot_reader(s)(1L), cuvis_read_slot(s, 1L))
  expect_identical(loads, 0L)
  expect_equal(read(3L)$values[1], 3)
  expect_equal(read(1L)$frame_flags, 80)
  expect_identical(loads, 1L)
  expect_error(read(4L), "failure")
  expect_identical(read(3L), cuvis_read_slot(s, 3L, mode = "reflectance"))
  expect_identical(loads, 3L)
  expect_identical(cuvis_slot_reader(s, "reflectance")(2L)$status, "missing")
  active <- FALSE
  expect_error(read(1L), "original active")
})
