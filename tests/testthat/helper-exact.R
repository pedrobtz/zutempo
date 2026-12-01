# Exact decimal arithmetic on doubles, an oracle for the conversions
# between POSIXct and Instant that works on decimal digits, independently
# of the engine's binary division. A finite double has a finite decimal
# expansion, which the C library's printf writes exactly.

# Skip unless printf writes the exact expansion of a double.
skip_without_exact_printf <- function() {
  exact <- paste0(
    "0.000000000000000000",
    "867361737988403547205962240695953369140625"
  )
  if (!identical(sprintf("%.60f", 2^-60), exact)) {
    testthat::skip("printf does not write exact decimal expansions")
  }
}

# The exact decimal expansion of non-negative finite doubles, as strings.
exact_decimal <- function(x) {
  stopifnot(all(is.finite(x)), all(x >= 0))
  # x = f * 2^e with f below 1: at most 53 - e fraction digits.
  e <- ifelse(x == 0, 0, floor(log2(x)) + 1)
  digits <- as.integer(pmin(pmax(53 - e + 1, 10), 1100))
  s <- sprintf("%.*f", digits, x)
  # Drop trailing zeros, keeping ten fraction digits for the rounding.
  sub("(\\.[0-9]{10}[0-9]*?)0*$", "\\1", s)
}

# Add one to non-negative decimal integer strings.
decimal_add_one <- function(s) {
  vapply(
    s,
    function(d) {
      digits <- as.integer(strsplit(d, "")[[1L]])
      i <- length(digits)
      while (i > 0L && digits[[i]] == 9L) {
        digits[[i]] <- 0L
        i <- i - 1L
      }
      if (i == 0L) {
        digits <- c(1L, digits)
      } else {
        digits[[i]] <- digits[[i]] + 1L
      }
      paste(digits, collapse = "")
    },
    "",
    USE.NAMES = FALSE
  )
}

# Finite doubles of seconds to nanoseconds, rounded half to even, as the
# strings epoch_nanoseconds() returns.
exact_ns_half_even <- function(x) {
  s <- exact_decimal(abs(x))
  int <- sub("\\..*$", "", s)
  frac <- sub("^[^.]*\\.", "", s)
  head <- substr(frac, 1L, 9L)
  next_digit <- substr(frac, 10L, 10L)
  rest <- substring(frac, 11L)
  ns <- sub("^0+(?=.)", "", paste0(int, head), perl = TRUE)
  odd <- as.integer(substring(ns, nchar(ns))) %% 2L == 1L
  sticky <- grepl("[1-9]", rest)
  up <- next_digit > "5" | (next_digit == "5" & (sticky | odd))
  ns[up] <- decimal_add_one(ns[up])
  ifelse(x < 0 & ns != "0", paste0("-", ns), ns)
}

# Non-negative decimal strings as a matrix of digits of value * 10^scale,
# one row per value, `width` integer digits.
decimal_digits <- function(s, scale, width) {
  int <- sub("\\..*$", "", s)
  frac <- ifelse(grepl("\\.", s), sub("^[^.]*\\.", "", s), "")
  stopifnot(all(nchar(frac) <= scale), all(nchar(int) <= width))
  padded <- paste0(
    strrep("0", width - nchar(int)),
    int,
    frac,
    strrep("0", scale - nchar(frac))
  )
  matrix(
    as.integer(unlist(strsplit(padded, ""))),
    nrow = length(s),
    byrow = TRUE
  )
}

decimal_add <- function(a, b) {
  m <- a + b
  for (j in rev(seq_len(ncol(m))[-1L])) {
    m[, j - 1L] <- m[, j - 1L] + m[, j] %/% 10L
    m[, j] <- m[, j] %% 10L
  }
  stopifnot(all(m[, 1L] < 10L))
  m
}

# The sign of a - b, row by row.
decimal_compare <- function(a, b) {
  d <- a - b
  nonzero <- d != 0L
  first <- max.col(nonzero, ties.method = "first")
  out <- sign(d[cbind(seq_len(nrow(d)), first)])
  out[rowSums(nonzero) == 0L] <- 0L
  out
}

# For positive doubles d and non-negative integer strings ns: is d the
# double nearest ns / 1e9, strictly? Compares 1e9 times the midpoints
# between d and its neighbours with ns, in exact decimals.
exact_is_nearest <- function(d, ns) {
  stopifnot(all(d > 0))
  e <- floor(log2(d))
  up <- 2^(e - 52)
  # Below a power of two the spacing halves.
  down <- ifelse(d == 2^e, up / 2, up)
  # 1 ns needs 83 fraction digits; the spacing below it, one more each.
  scale <- 130L
  width <- 40L
  value <- decimal_digits(exact_decimal(d), scale, width)
  half_up <- decimal_digits(exact_decimal(up / 2), scale, width)
  half_down <- decimal_digits(exact_decimal(down / 2), scale, width)
  # 1e9 * v as a decimal: shift the point nine places.
  shift <- function(m) {
    cbind(m[, -seq_len(9L), drop = FALSE], matrix(0L, nrow(m), 9L))
  }
  target <- decimal_digits(ns, scale, width)
  hi <- shift(decimal_add(value, half_up))
  # value - half_down <= target  <=>  value <= target + half_down
  below <- decimal_compare(shift(value), decimal_add(target, shift(half_down)))
  decimal_compare(target, hi) < 0L & below < 0L
}
