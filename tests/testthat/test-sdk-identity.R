test_that("a protocol can require an exact SDK build and library digest", {
  version <- "CUVIS test build 3"
  hash <- strrep("a", 64)
  observed <- hash
  ready <- FALSE
  local_mocked_bindings(
    cuvis_is_initialized = function() ready,
    cuvis_version = function() version,
    .cuvis_binary_sha = function() observed
  )
  fail <- function(...) {
    expect_error(cuvis_require_sdk(...), class = "cuvis_error_identity")
  }
  fail(version)
  ready <- TRUE
  expect_identical(cuvis_require_sdk(version)$sdk, version)
  expect_false(cuvis_require_sdk(version)$binary_checked)
  expect_true(cuvis_require_sdk(version, toupper(hash))$binary_checked)
  for (x in list("", NA_character_, "CUVIS", 123, matrix(version), c(version, version))) fail(x)
  for (x in list("", NA_character_, strrep("c", 64), matrix(hash), 123)) fail(version, x)
  observed <- NA_character_
  fail(version, hash)
  expect_false(cuvis_require_sdk(version)$binary_checked)
  expect_true(is.na(cuvis_require_sdk(version)$sdk_sha256))
})

test_that("ambiguous mappings cannot establish the binary identity", {
  path <- "/opt/sdk with spaces/libcuvis.so.3.6.1"
  line <- paste("1234-5678 r-xp 000000 08:04 100", path)
  expect_identical(.cuvis_binary_path(c(line, line, "/lib/libR.so")), path)
  expect_null(.cuvis_binary_path(c(line, paste0(line, " (deleted)"))))
  expect_null(.cuvis_binary_path(c(line, "/other/libcuvis.so")))
  expect_null(.cuvis_binary_path("/other/libcuvis.so.3.extra"))
  expect_null(.cuvis_binary_path(character()))
})
