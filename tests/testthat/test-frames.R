test_that("dataset inventories keep the recording explicit and media separate", {
  d <- withr::local_tempdir()
  files <- c("a", "a.hdr", "b.TIFF", "c.png", "d.mp4", "e.xml", "f.json",
             "g.cu3s.DEDUP.txt", "h.cu3s")
  file.create(file.path(d, files))
  local_mocked_bindings(cuvis_session = function(path) path,
                        cuvis_session_info = function(session) list(frames = 4L))
  expect_equal(nrow(cuvis_dataset("original.cu3s")$assets), 0L)
  x <- cuvis_dataset("original.cu3s", d)
  expect_identical(x$session, "original.cu3s")
  expect_equal(x$assets$role[match(files, x$assets$name)],
               c("envi_data", "envi_header", "tiff", "photo", "video",
                 "xml", "json", "text", "session"))
  expect_error(cuvis_dataset("x", tempfile()), "directory")
})

test_that("frame walks validate first, preserve order and deliver gaps", {
  seen <- integer()
  local_mocked_bindings(
    cuvis_session_count = function(session, item_type) 4L,
    cuvis_get_measurement = function(session, index, item_type) {
      if (index == 2L) NULL else index
    }
  )
  collect <- function(m, i) seen <<- c(seen, if (is.null(m)) -i else m)
  expect_error(cuvis_walk(NULL, collect, c(1, 5)), "out of range")
  expect_length(seen, 0)
  expect_identical(cuvis_walk(NULL, collect, c(4, 2, 1), "all_frames"), c(4L, 2L, 1L))
  expect_identical(seen, c(4L, -2L, 1L))
  expect_error(cuvis_walk(NULL, function(m, i) stop("interrupted")), "interrupted")
})

test_that("selections and channel keys reject ambiguous input", {
  m <- structure(list(handle = NULL), class = "cuvis_measurement")
  for (x in list(0, -1, NA_real_, Inf, TRUE, 1.5, integer(), matrix(1), 2^32)) {
    expect_error(cuvis_get_cube(m, rows = x), "positive whole")
  }
  local_mocked_bindings(cuvis_channels = function(measurement) {
    data.frame(key = c("text", "", "gps", "gps"), type = c("string", "unsupported", "gps", "gps"))
  })
  expect_error(cuvis_read_channel(m, ""), "nonempty")
  expect_error(cuvis_read_channel(m, "x"), class = "cuvis_error_channel")
  expect_error(cuvis_read_channel(m, "gps"), class = "cuvis_error_channel")
  expect_error(cuvis_read_channel(m, "text", bands = 1), "Only image")
  s <- structure(list(handle = NULL), class = "cuvis_session")
  expect_error(cuvis_get_reference(s, "wh"), "reference type")
})

test_that("SDK frame selection equals subsetting the reconstructed cube", {
  skip_if_no_sample_data()
  s <- cuvis_sample_session()
  info <- cuvis_session_info(s)
  expect_equal(info$frames, length(s))
  expect_gte(info$slots, info$frames)
  expect_true(is.na(info$fps) || info$fps > 0)
  m <- cuvis_get_measurement(s)
  cuvis_reprocess(cuvis_processing_context(s), m, "raw")
  x <- cuvis_get_cube(m)
  expect_true("cube" %in% cuvis_channels(m)$key)
  bands <- c(dim(x)[3], 1L)
  sel <- cuvis_read_channel(m, "cube", dim(x)[1], 1L, bands)
  expect_identical(as.vector(sel), as.vector(x[dim(x)[1], 1L, bands]))
  expect_identical(attr(sel, "wavelengths"), cuvis_get_wavelengths(m)[bands])
  expect_error(cuvis_get_cube(m, bands = dim(x)[3] + 1), "bands outside")
})
