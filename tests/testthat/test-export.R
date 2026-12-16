test_that("ENVI export produces output files", {
  skip_if_no_sample_data()
  session <- cuvis_sample_session()
  mesu <- cuvis_get_measurement(session, 1)
  ctx <- cuvis_processing_context(session)
  cuvis_reprocess(ctx, mesu, mode = "raw")

  # Use a not-yet-existing subdirectory so the exporter has to create it.
  dir <- file.path(withr::local_tempdir(), "envi_out")
  expect_false(dir.exists(dir))
  cuvis_export_envi(mesu, dir)
  expect_true(dir.exists(dir))

  # ENVI export should produce at least one .hdr file
  hdr_files <- list.files(dir, full.names = TRUE, pattern = "\\.hdr$", recursive = TRUE)
  expect_length(hdr_files, 1)
  header <- readLines(hdr_files[1], warn = FALSE)
  bands <- as.integer(sub(".*=", "", grep("^bands *=", header, value = TRUE)))
  expect_identical(bands, length(cuvis_get_wavelengths(mesu)))
  binary <- sub("[.]hdr$", "", hdr_files[1])
  expect_gt(file.size(binary), 0)
  first <- as.vector(cuvis_get_cube(mesu, rows = 1, cols = 1))
  # Camera counts may occupy one or two bytes.
  type <- as.integer(sub(".*=", "", grep("^data type *=", header, value = TRUE)))
  if (type %in% c(1L, 12L)) {
    expect_equal(readBin(binary, "integer", n = bands, size = if (type == 1) 1L else 2L,
                         signed = FALSE, endian = "little"), first)
  }
})

test_that("TIFF export produces output files", {
  skip_if_no_sample_data()
  session <- cuvis_sample_session()
  mesu <- cuvis_get_measurement(session, 1)
  ctx <- cuvis_processing_context(session)
  cuvis_reprocess(ctx, mesu, mode = "raw")

  dir <- withr::local_tempdir()
  cuvis_export_tiff(mesu, dir)

  tiff_files <- list.files(dir, full.names = TRUE, pattern = "\\.(tif|tiff)$",
                           recursive = TRUE, ignore.case = TRUE)
  expect_length(tiff_files, 1)
  expect_gt(file.size(tiff_files), 0)
  if (requireNamespace("tiff", quietly = TRUE)) {
    image <- tiff::readTIFF(tiff_files[1], info = TRUE)
    cube <- cuvis_get_cube(mesu)
    expect_identical(dim(image), dim(cube))
    scale <- 2^attr(image, "bits.per.sample") - 1
    expect_equal(as.vector(image[1, 1, ]) * scale, as.vector(cube[1, 1, ]))
  }
})

test_that("session export produces .cu3s file", {
  skip_if_no_sample_data()
  session <- cuvis_sample_session()
  mesu <- cuvis_get_measurement(session, 1)
  ctx <- cuvis_processing_context(session)
  cuvis_reprocess(ctx, mesu, mode = "raw")

  dir <- withr::local_tempdir()
  # The SDK qualification fixture must contain a complete exportable cube.
  # An unexpected export failure is a failure, not an unavailable-data skip.
  cuvis_export_session(mesu, dir)

  cu3s_files <- list.files(dir, full.names = TRUE, pattern = "\\.cu3s$",
                           recursive = TRUE, ignore.case = TRUE)
  expect_length(cu3s_files, 1)
  reopened <- cuvis_session(cu3s_files[1])
  expect_equal(length(reopened), 1)
  back <- cuvis_get_measurement(reopened)
  expect_identical(cuvis_get_cube(back), cuvis_get_cube(mesu))
})
