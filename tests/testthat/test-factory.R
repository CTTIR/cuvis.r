test_that("source role and file hashes are checked before opening the SDK", {
  path <- withr::local_tempfile(fileext = ".cu3")
  writeLines("source", path)
  hash <- .cuvis_file_sha(path)
  expect_identical(.cuvis_pinned_file(path, hash), normalizePath(path))
  expect_identical(.cuvis_pinned_file(path, toupper(hash)), normalizePath(path))
  for (x in list(NA, NA_character_, "bad", c(hash, hash), matrix(hash))) {
    expect_error(.cuvis_pinned_file(path, x), class = "cuvis_error_factory")
  }
  writeLines("changed", path)
  expect_error(.cuvis_pinned_file(path, hash), class = "cuvis_error_factory")
  expect_error(cuvis_read_snapshot(path, role = "white"),
               class = "cuvis_error_factory")
  expect_error(cuvis_read_snapshot(path, mode = "raw"),
               class = "cuvis_error_factory")
  expect_error(cuvis_read_snapshot(path, path, hash, hash),
               class = "cuvis_error_factory")
  new <- .cuvis_file_sha(path)
  expect_error(cuvis_read_snapshot(path, path, new, new),
               class = "cuvis_error_factory")
})

test_that("the manifest must account for every adjacent TIFF fragment", {
  dir <- withr::local_tempdir()
  path <- file.path(dir, "a.cu3")
  writeLines("source", path)
  expect_length(.cuvis_snapshot_parts(path, NULL), 0L)
  sidecar <- file.path(dir, "a_PANIMAGE.tiff")
  writeLines("pan", sidecar)
  pins <- c("_PANIMAGE.tiff" = .cuvis_file_sha(sidecar))
  expect_identical(.cuvis_snapshot_parts(path, pins), pins)
  expect_error(.cuvis_snapshot_parts(path, NULL), "all TIFF")
  expect_error(.cuvis_snapshot_parts(path, unname(pins)), "all TIFF")
  expect_error(.cuvis_snapshot_parts(path, c(pins, pins)), "all TIFF")
  writeLines("changed", sidecar)
  expect_error(.cuvis_snapshot_parts(path, pins), "SHA-256")
  writeLines("unlisted", file.path(dir, "a_cube.tif"))
  expect_error(.cuvis_snapshot_parts(path, pins), "all TIFF")
})

test_that("reference identity, original links and role pins must all match", {
  dir <- withr::local_tempdir()
  files <- c(dark = file.path(dir, "d.cu3"), white = file.path(dir, "w.cu3"))
  writeLines("dark", files[1])
  writeLines("white", files[2])
  files[] <- normalizePath(files)
  pins <- vapply(files, .cuvis_file_sha, character(1))
  frame <- data.frame(
    device_sha256 = "device", calibration_sha256 = "calibration",
    factory_calibration = 100, mode = 0L
  )
  ref <- frame
  local_mocked_bindings(
    .cuvis_snapshot_links = function(m) {
      if (is.null(m)) return(files)
      if (m == files[1]) files["white"] else character()
    },
    cuvis_snapshot = function(path) path,
    .cuvis_ref_info = function(m, verify_content) ref
  )
  read <- function(hashes) .cuvis_snapshot_refs(NULL, frame, hashes, "source")
  expect_identical(read(pins)$records$role, c("dark", "white"))
  expect_error(read(unname(pins)), "separate")
  expect_error(read(c(dark = pins[[1]], white = pins[[1]])), "separate")
  expect_error(read(c(dark = pins[[2]], white = pins[[1]])), "SHA-256")
  ref$device_sha256 <- "other"
  expect_error(read(pins), "device")
  ref <- frame
  ref$calibration_sha256 <- "other"
  expect_error(read(pins), "calibration")
  ref <- frame
  ref$factory_calibration <- NA
  expect_error(read(pins), "calibration")
  ref <- frame
  ref$mode <- 2L
  expect_error(read(pins), "calibration")
})

test_that("undocumented and relative reference links stop processing", {
  keys <- "other_ref"
  local_mocked_bindings(
    cuvis_channels = function(m) data.frame(key = keys),
    cuvis_read_channel = function(...) "ref.cu3"
  )
  expect_error(.cuvis_snapshot_links(NULL), "ambiguous")
  keys <- c("dark_ref", "dark_ref")
  expect_error(.cuvis_snapshot_links(NULL), "ambiguous")
  keys <- "white_ref"
  expect_error(.cuvis_snapshot_links(NULL), "unresolved")
})
