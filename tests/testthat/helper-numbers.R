# Numbers as arguments (design 6.11): vectors whose storage is written by
# hand, so that no test needs bit64 or zuint to make one, and every argument
# that takes a number.

# An integer64 vector from decimal text, as readRDS() gives one: the eight
# bytes of each integer in a double, the lowest number for NA. `class` is
# bit64's, or zuint's int64, which stores the same bits.
int64_storage <- function(x, class = "integer64") {
  x[is.na(x)] <- "-9223372036854775808"
  bytes <- as.raw(unlist(lapply(x, int64_bytes)))
  structure(
    readBin(bytes, "double", n = length(x), size = 8L, endian = "little"),
    class = class
  )
}

# The two's complement bytes of one integer, lowest first, by long division:
# no step holds a number above 2559.
int64_bytes <- function(x) {
  digits <- as.integer(strsplit(sub("^-", "", x), "")[[1L]])
  bytes <- integer(8L)
  for (i in seq_along(bytes)) {
    rest <- 0L
    for (j in seq_along(digits)) {
      value <- rest * 10L + digits[j]
      digits[j] <- value %/% 256L
      rest <- value %% 256L
    }
    bytes[i] <- rest
  }
  if (startsWith(x, "-")) {
    bytes <- 255L - bytes
    carry <- 1L
    for (i in seq_along(bytes)) {
      value <- bytes[i] + carry
      bytes[i] <- value %% 256L
      carry <- value %/% 256L
    }
  }
  bytes
}

zuint_int64_class <- c("zu_int64", "integer64")

# Every argument that takes a number: the function, its other arguments, the
# argument's name, and decimal text of values it accepts. An option takes one
# value. An argument added to the package belongs here.
number_sites <- function() {
  time_fields <- c(
    "hour",
    "minute",
    "second",
    "millisecond",
    "microsecond",
    "nanosecond"
  )
  duration_fields <- c(
    "years",
    "months",
    "weeks",
    "days",
    "hours",
    "minutes",
    "seconds",
    "milliseconds",
    "microseconds",
    "nanoseconds"
  )
  date_values <- list(
    year = c("2026", "-5", "0", NA),
    month = c("1", "12", NA),
    day = c("1", "28", NA)
  )
  time_values <- rep(list(c("0", "7", NA)), length(time_fields))
  names(time_values) <- time_fields
  duration_values <- rep(list(c("0", "3", "-3", NA)), length(duration_fields))
  names(duration_values) <- duration_fields
  date_time_values <- c(date_values, time_values)

  sites <- list()
  add <- function(fun, args, values) {
    for (arg in names(values)) {
      site <- list(fun = fun, args = args, arg = arg, values = values[[arg]])
      sites[[length(sites) + 1L]] <<- site
    }
  }
  date <- list(year = 2026, month = 1, day = 1)
  zone <- list(time_zone = "+01:00")
  add("plain_date", date, date_values)
  add("plain_year_month", date[1:2], date_values[1:2])
  add("plain_month_day", c(date[2:3], list(year = 2025)), date_values)
  add("plain_time", list(), time_values)
  add("plain_date_time", date, date_time_values)
  add("zoned_date_time", c(date, zone), date_time_values)
  add("duration", list(), duration_values)

  x <- list(
    date = plain_date("2026-01-31"),
    year_month = plain_year_month("2026-01"),
    month_day = plain_month_day("01-31"),
    time = plain_time("12:34:56.789123456"),
    date_time = plain_date_time("2026-01-31T12:34:56.789123456"),
    zoned = zoned_date_time("2026-01-31T12:34:56.789123456[+01:00]"),
    instant = instant("2026-01-31T12:34:56.789123456Z"),
    duration = duration("P3DT4H5M6.789123456S")
  )
  add("temporal_with", list(x$date), date_values)
  add("temporal_with", list(x$year_month), date_values[1:2])
  add("temporal_with", list(x$month_day), date_values)
  add("temporal_with", list(x$time), time_values)
  add("temporal_with", list(x$date_time), date_time_values)
  add("temporal_with", list(x$zoned), date_time_values)
  # The fields of a duration share one sign.
  add(
    "temporal_with",
    list(x$duration),
    lapply(duration_values, setdiff, y = "-3")
  )
  add("temporal_to_plain_date", list(x$year_month), date_values["day"])
  add("temporal_to_plain_date", list(x$month_day), date_values["year"])

  epoch <- list(x = c("0", "-1", "8640000000000000", NA))
  add("instant_from_epoch_milliseconds", list(), epoch)
  add("instant_from_epoch_nanoseconds", list(), epoch)

  increment <- list(rounding_increment = "5")
  other <- list(
    date = plain_date("2027-03-15"),
    year_month = plain_year_month("2027-09"),
    time = plain_time("23:59"),
    date_time = plain_date_time("2027-03-15T23:59"),
    zoned = zoned_date_time("2027-03-15T23:59[+01:00]"),
    instant = instant("2026-02-15T23:59Z")
  )
  units <- c(
    date = "day",
    year_month = "month",
    time = "minute",
    date_time = "minute",
    zoned = "minute",
    instant = "minute"
  )
  for (type in names(units)) {
    args <- list(x[[type]], other[[type]], smallest_unit = units[[type]])
    add("temporal_until", args, increment)
    add("temporal_since", args, increment)
  }
  digits <- list(fractional_second_digits = "3")
  for (type in c("time", "date_time", "zoned", "instant", "duration")) {
    args <- list(x[[type]], smallest_unit = "minute")
    add("temporal_round", args, increment)
    add("temporal_to_string", x[type], digits)
    add("format", x[type], digits)
  }
  # `x` and `other` are matched by position.
  sites <- lapply(sites, function(site) {
    if (is.null(names(site$args))) {
      return(site)
    }
    names(site$args)[names(site$args) %in% names(x)] <- ""
    site
  })
  names(sites) <- vapply(
    sites,
    function(site) {
      type <- if (length(site$args)) oldClass(site$args[[1L]])[1L]
      paste(c(site$fun, type, site$arg), collapse = " ")
    },
    ""
  )
  sites
}

# The value of a site's call with `number` as its argument, or the class of
# the error, or of a warning.
number_site_call <- function(site, number) {
  site$args[[site$arg]] <- number
  failed <- function(cnd) class(cnd)[[1L]]
  tryCatch(do.call(site$fun, site$args), error = failed, warning = failed)
}

# number_site_call() with `make(values)` at each site.
number_site_calls <- function(sites, make) {
  lapply(sites, function(site) number_site_call(site, make(site$values)))
}

# The error of a site's call as text: its class, then its index or option.
number_site_error <- function(site, number) {
  site$args[[site$arg]] <- number
  tryCatch(
    {
      do.call(site$fun, site$args)
      "no error"
    },
    error = function(cnd) {
      paste(c(class(cnd)[[1L]], cnd$index, cnd$option), collapse = " ")
    }
  )
}

# The sites whose argument is an option, which takes one number and is named
# in its errors.
number_site_is_option <- function(sites) {
  options <- c("rounding_increment", "fractional_second_digits")
  vapply(sites, function(site) site$arg %in% options, NA)
}

# Vectors with numeric storage that is not simply the number: zutempo knows
# none of these classes. Their packages need not be installed.
unknown_numbers <- function() {
  # As lubridate's Duration: inherits(x, "numeric") is TRUE.
  s4 <- methods::setClass(
    "ztp_s4_number",
    contains = "numeric",
    where = environment()
  )
  # As nanotime's nanotime, an S4 class over integer64.
  nanotime <- unclass(int64_storage("5"))
  class(nanotime) <- structure("nanotime", package = ".GlobalEnv")
  list(
    # zuint's decimal128 of 5, as it is stored.
    decimal128 = structure(
      complex(real = 5 * 2^-1074, imaginary = 0),
      precision = 38L,
      scale = 0L,
      class = c("zu_decimal128", "zu_decimal")
    ),
    units = structure(
      5,
      units = structure(
        list(numerator = "min", denominator = character()),
        class = "symbolic_units"
      ),
      class = "units"
    ),
    s4 = s4(5),
    nanotime = asS4(nanotime),
    ITime = structure(5L, class = "ITime"),
    yearmon = structure(5, class = "yearmon"),
    made_up = structure(5, class = "ztp_unknown"),
    wrapped = I(structure(5, class = "ztp_unknown")),
    # Not integer64's storage.
    integer_storage = structure(5L, class = "integer64")
  )
}

# The number 5 in classes whose storage is the number.
plain_numbers <- function() {
  list(
    integer = 5L,
    matrix = matrix(5),
    AsIs = I(5),
    noquote = noquote(5),
    roman = utils::as.roman("V"),
    octmode = as.octmode(5L),
    hexmode = as.hexmode(5L),
    table = table(rep("a", 5L)),
    xtabs = stats::xtabs(~a, data.frame(a = rep("a", 5L))),
    summary = structure(5, class = c("summaryDefault", "table")),
    ts = stats::ts(5),
    # Hmisc, with and without the base type; haven; tibble's num().
    labelled = structure(5, label = "n", class = "labelled"),
    labelled_integer = structure(
      5L,
      label = "n",
      class = c("labelled", "integer")
    ),
    haven_labelled = structure(
      5,
      labels = c(five = 5),
      class = c("haven_labelled", "vctrs_vctr", "double")
    ),
    pillar_num = structure(
      5,
      class = c("pillar_num", "pillar_vctr", "vctrs_vctr", "double")
    ),
    numeric = structure(5, class = c("ztp_unknown", "numeric"))
  )
}

# fun(...) in a new R process with this build of zutempo attached: the
# installed package, or the sources when the tests run from them (devtools).
# The arguments go through saveRDS(), and `fun` and any function among them
# run in the global environment.
in_new_process <- function(fun, ...) {
  path <- getNamespaceInfo(asNamespace("zutempo"), "path")
  globally <- function(x) {
    if (is.function(x)) {
      environment(x) <- globalenv()
    }
    x
  }
  dir <- withr::local_tempdir()
  files <- file.path(dir, c("script.R", "job.rds", "value.rds"))
  job <- list(
    fun = globally(fun),
    args = lapply(list(...), globally),
    path = path,
    source = !file.exists(file.path(path, "Meta")),
    libraries = .libPaths()
  )
  saveRDS(job, files[2L])
  writeLines(
    c(
      "files <- commandArgs(TRUE)",
      "job <- readRDS(files[1L])",
      ".libPaths(job$libraries)",
      "if (job$source) {",
      "  load_all <- getExportedValue(\"pkgload\", \"load_all\")",
      "  load_all(",
      "    job$path,",
      "    compile = FALSE,",
      "    helpers = FALSE,",
      "    attach_testthat = FALSE,",
      "    quiet = TRUE",
      "  )",
      "} else {",
      "  library(\"zutempo\", lib.loc = dirname(job$path))",
      "}",
      "saveRDS(do.call(job$fun, job$args), files[2L])"
    ),
    files[1L]
  )
  # R CMD check sets R_TESTS to a file that only its own process can find.
  withr::local_envvar(R_TESTS = "")
  output <- suppressWarnings(system2(
    file.path(R.home("bin"), "Rscript"),
    c("--vanilla", shQuote(files)),
    stdout = TRUE,
    stderr = TRUE
  ))
  if (!file.exists(files[3L])) {
    stop("the new R process failed:\n", paste(output, collapse = "\n"))
  }
  readRDS(files[3L])
}
