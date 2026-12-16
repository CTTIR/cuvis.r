test_that("frame words retain unsigned identity across the R integer limit", {
  x <- c(0, 1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 80, 2^31, 2^32 - 1, NA)
  f <- cuvis_decode_flags(x)
  expect_identical(f$raw, x)
  expect_equal(f$known_bits, x %% 1024)
  expect_equal(f$unknown_bits, c(rep(0, 12), 2^31, 2^32 - 1024, NA))
  expect_identical(f$missing, is.na(x))
  expect_named(f$flags, c(
    "overilluminated", "poor_reference", "poor_white_balancing",
    "dark_inttime", "dark_temp", "white_inttime", "white_temp",
    "whitedark_inttime", "whitedark_temp", "pan_overilluminated"
  ))
  expect_equal(f$dictionary$bit, 2^(0:9))
  expect_equal(unname(do.call(cbind, f$flags)[2:11, ]), diag(10) == 1)
  expect_equal(which(f$flags$dark_temp), c(6L, 12L, 14L))
  expect_equal(which(f$flags$white_temp), c(8L, 12L, 14L))
  expect_true(all(vapply(f$flags, function(mask) is.na(mask[15]), logical(1))))
  all_words <- 0:1023
  bits <- cuvis_decode_flags(all_words)
  for (j in seq_len(nrow(bits$dictionary))) {
    bit <- bits$dictionary$bit[j]
    expect_identical(bits$flags[[j]], (all_words %/% bit) %% 2L == 1L)
  }
})

test_that("all unsigned 16-bit pixel words preserve scope and shape", {
  words <- matrix(0:65535, nrow = 256L)
  dimnames(words) <- list(as.character(1:256), NULL)
  cube <- cuvis_decode_flags(words, "cube")
  pan <- cuvis_decode_flags(words, "pan")
  expect_identical(cube$raw, words)
  expect_identical(cube$flags, pan$flags)
  expect_true(all(pan$dictionary$scope == "pan"))
  expect_true(all(cube$dictionary$scope == "cube"))
  expect_named(cube$flags, c(
    "overilluminated", "bad_pixel", "overilluminated_reference",
    "underflow_measurement_min_dark", "underflow_white_min_dark",
    "reference_calc_overflow", "incomplete"
  ))
  for (j in 1:7) {
    expect_identical(cube$flags[[j]], (words %/% (2^(j - 1))) %% 2 == 1)
  }
  expect_equal(cube$unknown_bits, words - words %% 128L)
  expect_equal(cube$known_bits + cube$unknown_bits, words)
  q <- cuvis_quality(0L, words)
  expect_equal(sum(q$eligible %in% TRUE), 1)
  expect_equal(sum(q$eligible %in% FALSE), 65024)
  expect_equal(sum(is.na(q$eligible)), 511)
  expect_equal(unname(q$evidence$pixel_counts[1:7]), rep(32768, 7))
  expect_equal(q$evidence$pixel_counts[["unknown_bits"]], 65408)
  expect_identical(dimnames(q$eligible), dimnames(words))
})

test_that("native use distinguishes reference warnings from saturation", {
  words <- matrix(c(0L, 8L, 16L, 24L, 128L, NA_integer_), nrow = 2L)
  expected <- matrix(c(TRUE, FALSE, FALSE, FALSE, NA, NA), nrow = 2L)
  a <- cuvis_quality(80L, words, "native")
  expect_true(a$frame_eligible)
  expect_identical(a$frame_reasons, c("dark_temp", "white_temp"))
  expect_identical(a$eligible, expected)
  expect_identical(a$pixel_eligible, expected)
  expect_identical(a$quality, words)
  expect_identical(a$frame_flags, 80L)
  expect_identical(a$evidence$contract, "cuvis-quality-v1")
  expect_false(a$evidence$calibration_verified)
  expect_equal(a$evidence$pixel_unknown_bits[1, 3], 128L)
  expect_identical(a$pixel_reasons, c(
    "underflow_measurement_min_dark", "underflow_white_min_dark",
    "unknown_bits", "missing"
  ))
  expect_equal(a$evidence$pixel_counts[["underflow_white_min_dark"]], 2)
  b <- cuvis_quality(2L, words, "native")
  expect_identical(b$frame_reasons, "poor_reference")
  expect_identical(b$eligible, expected)
  for (flag in c(1L, 4L, 81L)) {
    expect_false(cuvis_quality(flag, words, "native")$frame_eligible)
  }
  pan <- cuvis_quality(512L, words, "pan")
  expect_identical(pan$evidence$scope, "pan")
  expect_false(pan$frame_eligible)
  expect_true(cuvis_quality(512L, words, "native")$frame_eligible)
  domains <- c("raw", "reflectance", "dark_subtract", "spectral_radiance")
  for (domain in domains) {
    expect_false(cuvis_quality(80L, words, domain)$frame_eligible)
    expect_false(cuvis_quality(2L, words, domain)$frame_eligible)
  }
  expect_true(all(!cuvis_quality(80L, words)$eligible))
})

test_that("missing evidence remains distinct from explicit exclusion", {
  q <- matrix(c(0, 128, 129, NA_real_), 2L)
  a <- cuvis_quality(2^31 + 80, q, "native")
  expect_true(is.na(a$frame_eligible))
  reasons <- c("dark_temp", "white_temp", "unknown_bits")
  expect_identical(a$frame_reasons, reasons)
  expect_equal(a$evidence$frame_unknown_bits, 2^31)
  expect_identical(a$eligible, matrix(c(NA, NA, FALSE, NA), 2L))
  expect_identical(cuvis_quality(NA, q)$frame_reasons, "missing")
  expect_true(is.na(cuvis_quality(0, q, "unknown")$frame_eligible))
  absent <- cuvis_quality(0L)
  expect_true(is.na(absent$eligible))
  expect_false(absent$evidence$plane_available)
  expect_identical(absent$pixel_reasons, "missing")
  expect_null(absent$quality)
  expect_true(all(is.na(absent$evidence$pixel_counts)))
  expect_true(all(is.na(cuvis_quality(0L, matrix(NA, 2, 3))$eligible)))
  expect_identical(cuvis_quality(0L, matrix(0L))$eligible, matrix(TRUE))
})

test_that("invalid labels, word widths and shapes stop before classification", {
  for (x in list(-1, Inf, NaN, 0.1, 2^32, TRUE, "1", numeric(), factor("1"))) {
    expect_error(cuvis_decode_flags(x), class = "cuvis_error_quality")
  }
  for (scope in list("c", "pixel", NA_character_, c("frame", "cube"))) {
    expect_error(cuvis_decode_flags(0, scope), class = "cuvis_error_quality")
  }
  for (domain in list("n", "cube", NA_character_, c("native", "pan"))) {
    expect_error(
      cuvis_quality(0, matrix(0), domain), class = "cuvis_error_quality"
    )
  }
  for (x in list(0, matrix(65536), matrix(-1), array(1, c(1, 1, 1)))) {
    expect_error(cuvis_quality(0, x), class = "cuvis_error_quality")
  }
  expect_error(cuvis_quality(1:2), class = "cuvis_error_quality")
  expect_error(cuvis_quality(matrix(0)), class = "cuvis_error_quality")
})

test_that("reprocessing can clear flags without validating the source", {
  local_mocked_bindings(
    cuvis_get_measurement = function(...) {
      m <- new.env()
      m$flags <- 2L
      m
    },
    cuvis_get_metadata = function(m) list(measurement_flags = m$flags),
    cuvis_processing_context = function(...) list(),
    cuvis_reprocess = function(ctx, m, ...) m$flags <- 0L,
    .cuvis_channel_index = function(m) {
      data.frame(key = c("cube", "cube_info_layer"), type = "image", bands = 1L)
    },
    .cuvis_provenance = function(...) list(),
    cuvis_read_channel = function(m, key, ...) {
      array(m$flags * 8L, c(1L, 1L, 1L))
    }
  )
  stored <- cuvis_read_slot(NULL, 1L)
  result <- cuvis_read_slot(NULL, 1L, mode = "reflectance")
  expect_identical(stored$frame_flags, result$before$measurement_flags)
  expect_identical(stored$frame_flags, 2L)
  expect_identical(result$frame_flags, result$after$measurement_flags)
  expect_identical(result$frame_flags, 0L)
  expect_identical(stored$quality, matrix(16L))
  expect_identical(result$stored_quality, stored$quality)
  expect_identical(stored$stored_quality, stored$quality)
  expect_identical(result$provenance$stored_quality_status, "available")
  expect_true(result$provenance$stored_quality_available)
  expect_identical(result$quality, matrix(0L))
  a <- cuvis_quality(stored$frame_flags, stored$quality)
  b <- cuvis_quality(result$frame_flags, result$quality)
  expect_true(b$eligible[1])
  combined <- a$eligible & b$eligible
  expect_false(combined[1])
  expect_false(b$evidence$calibration_verified)
  local_mocked_bindings(
    cuvis_read_channel = function(...) array(65536, c(1L, 1L, 1L))
  )
  expect_error(cuvis_read_slot(NULL, 1L), "Quality plane")
})

test_that("a missing plane and a sensor-only original have distinct evidence", {
  original <- data.frame(key = c("cube", "cube_info_layer"), type = "image",
                         height = 3L, width = 4L, bands = 1L)
  effective <- original
  local_mocked_bindings(
    cuvis_get_measurement = function(...) new.env(),
    cuvis_get_metadata = function(m) list(measurement_flags = 0L),
    cuvis_processing_context = function(...) list(),
    cuvis_reprocess = function(ctx, m, ...) m$processed <- TRUE,
    .cuvis_channel_index = function(m) {
      if (isTRUE(m$processed)) effective else original
    },
    .cuvis_provenance = function(...) list(),
    cuvis_read_channel = function(m, key, rows, cols, ...) {
      expect_identical(rows, c(2L, 1L))
      expect_identical(cols, 3L)
      array(0L, c(2L, 1L, 1L))
    }
  )
  read <- function() {
    cuvis_read_slot(
      NULL, 1L, rows = c(2L, 1L), cols = 3L, mode = "reflectance"
    )
  }
  expect_identical(read()$stored_quality, matrix(0L, 2L, 1L))
  original$height[2] <- 4L
  expect_error(read(), "Quality plane")
  original$height[1] <- 4L
  expect_identical(read()$provenance$stored_quality_status, "grid_mismatch")
  expect_null(read()$stored_quality)
  original <- effective[1L, ]
  expect_identical(read()$provenance$stored_quality_status, "missing_plane")
  expect_false(read()$provenance$stored_quality_available)
  original$key <- "sensor"
  sensor <- read()
  expect_identical(sensor$provenance$stored_quality_status, "no_stored_image")
  expect_null(sensor$stored_quality)
  expect_identical(sensor$quality, matrix(0L, 2L, 1L))
  expect_identical(sensor$status, "ok")
})
