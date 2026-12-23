# Exact decimal arithmetic on doubles, an oracle for the conversions
# between POSIXct and Instant that works on decimal digits, independently
# of the engine's binary division. A finite double has a finite decimal
# expansion, computed here with integer arithmetic alone. Base R's
# sprintf() is not the oracle: on Windows it formats through R's bundled
# trio, which works in long double, and on Windows arm64, where long double
# is a double, its digits go wrong from about the 16th significant one.

# The exact decimal expansion of one non-negative finite double. x is
# m * 2^p with m a whole number below 2^53, so it is m * 5^-p / 10^-p for
# p below zero and m * 2^p otherwise. The product is kept in base-10^7
# limbs, most significant first; every step stays an exact double.
exact_decimal_one <- function(x) {
  if (x == 0) {
    return("0")
  }
  p <- floor(log2(x)) - 52
  # log2() may be off by one next to a power of two: m is in [2^52, 2^53).
  while (x / 2^p >= 2^53) p <- p + 1
  while (x / 2^p < 2^52 && p > -1074) p <- p - 1
  m <- x / 2^p
  stopifnot(m == floor(m), m < 2^53)
  base <- 1e7
  limbs <- c(m %/% base^2, (m %/% base) %% base, m %% base)
  times <- function(limbs, f) {
    carry <- 0
    for (i in rev(seq_along(limbs))) {
      v <- limbs[[i]] * f + carry
      limbs[[i]] <- v %% base
      carry <- v %/% base
    }
    while (carry > 0) {
      limbs <- c(carry %% base, limbs)
      carry <- carry %/% base
    }
    limbs
  }
  k <- 0
  if (p < 0) {
    k <- -p
    left <- k
    while (left > 0) {
      step <- min(left, 10)
      limbs <- times(limbs, 5^step)
      left <- left - step
    }
  } else {
    left <- p
    while (left > 0) {
      step <- min(left, 20)
      limbs <- times(limbs, 2^step)
      left <- left - step
    }
  }
  digits <- paste0(
    as.character(as.integer(limbs[[1L]])),
    paste(sprintf("%07d", as.integer(limbs[-1L])), collapse = "")
  )
  digits <- sub("^0+(?=.)", "", digits, perl = TRUE)
  if (k == 0) {
    return(digits)
  }
  if (nchar(digits) <= k) {
    digits <- paste0(strrep("0", k - nchar(digits) + 1), digits)
  }
  n <- nchar(digits)
  paste0(substr(digits, 1L, n - k), ".", substr(digits, n - k + 1L, n))
}

# The exact decimal expansion of non-negative finite doubles, as strings,
# with at least ten fraction digits for the rounding and no trailing zeros
# beyond them.
exact_decimal <- function(x) {
  stopifnot(all(is.finite(x)), all(x >= 0))
  s <- vapply(x, exact_decimal_one, "", USE.NAMES = FALSE)
  frac <- ifelse(grepl(".", s, fixed = TRUE), sub("^[^.]*\\.", "", s), "")
  int <- sub("\\..*$", "", s)
  frac <- sub("0+$", "", frac)
  frac <- paste0(frac, strrep("0", pmax(10L - nchar(frac), 0L)))
  paste0(int, ".", frac)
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
