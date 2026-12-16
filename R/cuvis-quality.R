# The named macros and adjacent descriptions in cuvis.h define these words.
# Each scope uses a contiguous low-bit mask. Preserve higher bits verbatim.
.cuvis_quality_dictionary <- function(scope) {
  if (scope == "frame") {
    labels <- c(
      "overilluminated", "poor_reference", "poor_white_balancing",
      "dark_inttime", "dark_temp", "white_inttime", "white_temp",
      "whitedark_inttime", "whitedark_temp", "pan_overilluminated"
    )
    meaning <- c(
      "Spectral sensor overexposure", "Poor reference quality",
      "White balancing detected bad data", "Dark integration time mismatch",
      "Dark temperature mismatch", "White integration time mismatch",
      "White temperature mismatch", "White-dark integration time mismatch",
      "White-dark temperature mismatch", "Pan sensor overexposure"
    )
    prefix <- "CUVIS_MESU_FLAG_"
  } else {
    labels <- c(
      "overilluminated", "bad_pixel", "overilluminated_reference",
      "underflow_measurement_min_dark", "underflow_white_min_dark",
      "reference_calc_overflow", "incomplete"
    )
    meaning <- c(
      "Overexposure", "Bad pixel", "Overexposed white reference",
      "Measurement darker than dark reference",
      "White reference darker than dark reference",
      "Reflectance calculation reached the format limit", "Incomplete spectrum"
    )
    prefix <- "CUVIS_MESU_INFO_"
  }
  data.frame(
    scope = scope, bit = as.integer(2^(seq_along(labels) - 1L)),
    reason = labels, symbol = paste0(prefix, chartr("a-z", "A-Z", labels)),
    meaning = meaning, stringsAsFactors = FALSE
  )
}

.cuvis_words <- function(words, scope) {
  if (is.logical(words) && !is.object(words) && all(is.na(words))) {
    storage.mode(words) <- "integer"
  }
  frame <- scope == "frame"
  top <- if (frame) 2^32 - 1 else 65535L
  if (!is.numeric(words) || is.object(words) || !length(words) ||
        any(is.nan(words)) ||
        any(words < 0 | words > top | words != floor(words), na.rm = TRUE)) {
    cli_abort(
      "Supply unsigned {if (frame) 32L else 16L}-bit words or missing values.",
      class = c("cuvis_error_quality", "cuvis_error")
    )
  }
  lower <- words %% (if (frame) 1024L else 128L)
  list(raw = words, known_bits = lower, unknown_bits = words - lower,
       missing = is.na(words))
}

#' Decode SDK quality flags without changing the source words
#'
#' Frame flags are unsigned 32-bit measurement metadata. A cube info word
#' applies to the whole spectrum at one pixel. A pan info word refers only
#' to its pan pixel. The two planes must remain separate. The decoder uses
#' the named bit definitions in the CUVIS 3.5.3 and 3.6.1 headers and works
#' with a stub build. Multiple reasons may be present at the same position.
#'
#' @param flags Numeric vector or array of unsigned words. Missing values
#'   propagate. Pass high frame bits as exact numeric values.
#' @param scope Exact word family, one of "frame", "cube" or "pan".
#' @return A list of input words `raw`, numeric `known_bits` and
#'   `unknown_bits`, logical `missing`, a named list `flags` of logical
#'   masks with the input dimensions, and `dictionary` giving the scope,
#'   bit, reason, SDK symbol and meaning. Zero means no reported flag.
#' @examples
#' x <- cuvis_decode_flags(c(0, 80, 2^31, NA))
#' x$flags$dark_temp
#' x$unknown_bits
#' cuvis_decode_flags(matrix(c(0L, 24L), 1), "cube")$dictionary
#' @export
cuvis_decode_flags <- function(flags, scope = "frame") {
  if (!is.character(scope) || length(scope) != 1L ||
        !scope %in% c("frame", "cube", "pan")) {
    cli_abort(
      "Unknown quality scope.",
      class = c("cuvis_error_quality", "cuvis_error")
    )
  }
  d <- .cuvis_quality_dictionary(scope)
  word <- .cuvis_words(flags, scope)
  word$flags <- lapply(d$bit, function(bit) {
    selected <- bitwAnd(word$known_bits, bit) != 0L
    attributes(selected) <- attributes(word$raw)
    selected
  })
  names(word$flags) <- d$reason
  word$dictionary <- d
  word
}

#' Evaluate native or calibrated support for one measurement
#'
#' Use the reported flags and the matching info plane of an original slot
#' from [cuvis_read_slot()]. The default requires a clean measurement and
#' clean local info. Neither a passing flag check nor a known processing
#' mode establishes calibration, reference identity, units or validity of a
#' physiological interpretation.
#'
#' @details
#' Only the explicitly selected "native" domain permits description of
#' stored spectral numbers with reference warnings. It retains frame bits
#' 2 and 8 through 256 as warnings. Pan saturation (512) does not
#' describe spectral saturation. Spectral overexposure (1) and poor white
#' balancing (4) still block native use. Any known nonzero info bit excludes
#' the complete spectrum at its pixel. Absence of a plane or unknown bits
#' never create support. An explicit exclusion takes precedence over
#' uncertainty. Use separate calls with the matching plane for pan data.
#'
#' @param frame_flags One unsigned measurement word, or `NA`.
#' @param quality A nonempty matrix of unsigned 16-bit pixel words in the
#'   same spatial order as the data, or `NULL` for an unavailable plane.
#' @param domain Exact string. "reflectance", "raw", "dark_subtract",
#'   "spectral_radiance" and "pan" require clean quality. "native"
#'   is limited to descriptive use of stored spectral values. "unknown"
#'   cannot establish eligibility.
#' @return A list retaining `domain`, `frame_flags`, `quality`, scalar
#'   `frame_eligible`, local `pixel_eligible` and joint `eligible`.
#'   Matrix results match the supplied plane. With a missing plane the
#'   local result is scalar `NA`. Only `TRUE` indicates support. An exclusion
#'   is `FALSE` and unresolved evidence is `NA`. Character vectors
#'   `frame_reasons` and `pixel_reasons` name the observed flags.
#'   `evidence` records policy, scope, unknown bits, overlapping pixel
#'   counts and the calibration boundary. Counts are missing for an absent
#'   plane. A reprocessed measurement can lose its original warnings.
#'   Check the stored and effective words separately and require support
#'   from both on the same grid before further calibration checks.
#' @examples
#' q <- matrix(c(0L, 16L, 24L, NA_integer_), 2L)
#' cuvis_quality(80L, q)$eligible
#' native <- cuvis_quality(80L, q, domain = "native")
#' native$frame_reasons
#' native$eligible
#' @seealso [cuvis_decode_flags()]
#' @export
cuvis_quality <- function(frame_flags, quality = NULL, domain = "reflectance") {
  domains <- c("reflectance", "raw", "dark_subtract", "spectral_radiance",
               "pan", "native", "unknown")
  if (!is.character(domain) || length(domain) != 1L || !domain %in% domains ||
        length(frame_flags) != 1L || !is.null(dim(frame_flags)) ||
        (!is.null(quality) && !is.matrix(quality))) {
    cli_abort(
      "Supply one frame word, an optional pixel matrix and a valid domain.",
      class = c("cuvis_error_quality", "cuvis_error")
    )
  }
  scope <- if (domain == "pan") "pan" else "cube"
  f <- cuvis_decode_flags(unname(frame_flags))
  p <- .cuvis_words(if (is.null(quality)) NA_integer_ else quality, scope)
  fd <- f$dictionary
  pd <- .cuvis_quality_dictionary(scope)
  reasons <- fd$reason[vapply(f$flags, isTRUE, logical(1))]
  if (f$missing) reasons <- c(reasons, "missing")
  if (isTRUE(f$unknown_bits > 0)) reasons <- c(reasons, "unknown_bits")
  if (domain == "unknown") reasons <- c(reasons, "unknown_domain")
  blocking <- if (domain == "native") c(1L, 4L) else fd$bit
  frame_ok <- if (any(fd$reason[fd$bit %in% blocking] %in% reasons)) {
    FALSE
  } else if (f$missing || f$unknown_bits != 0 || domain == "unknown") {
    NA
  } else {
    TRUE
  }

  # Local bit counts overlap. A compact histogram avoids seven image masks.
  counts <- tabulate(p$known_bits + 1L, nbins = 128L)
  n <- vapply(pd$bit, function(bit) {
    sum(counts[bitwAnd(0:127, bit) != 0L])
  }, numeric(1))
  names(n) <- pd$reason
  n <- c(n, unknown_bits = sum(p$unknown_bits > 0, na.rm = TRUE),
         missing = sum(p$missing))
  pixel_reasons <- names(n)[n > 0]
  if (is.null(quality)) n[] <- NA_real_
  pixel_ok <- p$known_bits == 0L
  pixel_ok[pixel_ok & !p$missing & p$unknown_bits != 0] <- NA
  list(
    domain = domain, frame_flags = frame_flags, quality = quality,
    frame_eligible = frame_ok, pixel_eligible = pixel_ok,
    eligible = pixel_ok & frame_ok, frame_reasons = reasons,
    pixel_reasons = pixel_reasons,
    evidence = list(
      contract = "cuvis-quality-v1", scope = scope,
      frame_unknown_bits = f$unknown_bits, pixel_unknown_bits = p$unknown_bits,
      frame_blocking_bits = blocking, pixel_counts = n,
      plane_available = !is.null(quality), calibration_verified = FALSE
    )
  )
}
