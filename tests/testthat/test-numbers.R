# Numbers as arguments (design 6.11): integer64 is read from its storage,
# whatever is loaded, and a class zutempo does not know is refused (#183).

test_that("int64_storage() writes the bits of an integer64", {
  bits <- function(x) {
    rev(as.integer(writeBin(
      unclass(int64_storage(x)),
      raw(),
      endian = "little"
    )))
  }
  expect_identical(bits("1"), c(rep(0L, 7), 1L))
  expect_identical(bits("-1"), rep(255L, 8))
  expect_identical(bits("258"), c(rep(0L, 6), 1L, 2L))
  expect_identical(bits("9223372036854775807"), c(127L, rep(255L, 7)))
  expect_identical(bits(NA), c(128L, rep(0L, 7)))
  # 2^53 + 1, which no double holds.
  expect_identical(bits("9007199254740993"), c(0L, 32L, rep(0L, 5), 1L))
  text <- c("1767225600123456789", "-1767225600123456789", "0", "-7", NA)
  skip_if_not_installed("bit64")
  expect_identical(
    writeBin(unclass(int64_storage(text)), raw()),
    writeBin(unclass(bit64::as.integer64(text)), raw())
  )
})

test_that("integer64 reads the same with bit64, zuint or neither loaded (#183)", {
  sites <- number_sites()
  # What a double field cannot hold, and what epoch nanoseconds can.
  beyond <- "9007199254740993"
  exact <- c(
    beyond,
    "-9007199254740993",
    "1767225600123456789",
    "9223372036854775807",
    "-9223372036854775807",
    NA
  )
  field <- list(fun = "duration", args = list(), arg = "nanoseconds")
  epoch <- list(
    fun = "instant_from_epoch_nanoseconds",
    args = list(),
    arg = "x"
  )
  # The oracle: the same calls with doubles, or with decimal text where a
  # double is not enough.
  expected <- c(
    number_site_calls(sites, as.double),
    list(
      field = "zutempo_range_error",
      epoch = instant_from_epoch_nanoseconds(exact),
      decimal = "zutempo_type_error"
    )
  )
  failed <- vapply(expected[names(sites)], is.character, NA) &
    !grepl("^(format|temporal_to_string) ", names(sites))
  expect_identical(names(sites)[failed], character())

  run <- function(sites, numbers, package, call) {
    if (!is.null(package)) {
      loadNamespace(package)
    }
    list(
      values = Map(call, sites, numbers),
      loaded = intersect(c("bit64", "zuint"), loadedNamespaces())
    )
  }
  sites <- c(sites, list(field = field, epoch = epoch, decimal = epoch))
  sites$field$values <- beyond
  sites$epoch$values <- exact
  for (class in list("integer64", zuint_int64_class)) {
    numbers <- lapply(sites, function(site) int64_storage(site$values, class))
    # Whose package makes it a number to is.numeric().
    numbers$decimal <- unknown_numbers()$decimal128
    here <- Map(number_site_call, sites, numbers)
    expect_identical(here, expected)
    # Reading loads neither package.
    got <- in_new_process(run, sites, numbers, NULL, number_site_call)
    expect_identical(got$values, expected)
    expect_identical(got$loaded, character())
    for (package in c("bit64", "zuint")) {
      if (!requireNamespace(package, quietly = TRUE)) {
        next
      }
      got <- in_new_process(run, sites, numbers, package, number_site_call)
      expect_identical(got$values, expected, info = package)
      expect_true(package %in% got$loaded)
    }
  }
})

test_that("integer64 epoch nanoseconds are exact over the whole range (#183)", {
  text <- c(
    # Either side of 2^53, where a double begins to round.
    "9007199254740991",
    "9007199254740992",
    "9007199254740993",
    "-9007199254740991",
    "-9007199254740992",
    "-9007199254740993",
    "9223372036854775807",
    "-9223372036854775807",
    "1767225600123456789",
    "0",
    "-1",
    NA
  )
  expected <- instant(c(
    "1970-04-15T05:59:59.254740991Z",
    "1970-04-15T05:59:59.254740992Z",
    "1970-04-15T05:59:59.254740993Z",
    "1969-09-18T18:00:00.745259009Z",
    "1969-09-18T18:00:00.745259008Z",
    "1969-09-18T18:00:00.745259007Z",
    "2262-04-11T23:47:16.854775807Z",
    "1677-09-21T00:12:43.145224193Z",
    "2026-01-01T00:00:00.123456789Z",
    "1970-01-01T00:00Z",
    "1969-12-31T23:59:59.999999999Z",
    NA
  ))
  for (class in list("integer64", zuint_int64_class)) {
    x <- int64_storage(text, class)
    expect_silent(got <- instant_from_epoch_nanoseconds(x))
    expect_identical(got, expected)
  }
  # Random integers of every size, against the reader of decimal text.
  withr::local_seed(183)
  text <- vapply(
    1:500,
    function(i) {
      digits <- sample(0:9, sample(1:18, 1L), replace = TRUE)
      digits[1L] <- sample(1:9, 1L)
      paste0(sample(c("", "-"), 1L), paste(digits, collapse = ""))
    },
    ""
  )
  expect_identical(
    instant_from_epoch_nanoseconds(int64_storage(text)),
    instant_from_epoch_nanoseconds(text)
  )
})

test_that("an integer64 no double holds is a range error in a field (#183)", {
  held <- c("9007199254740991", "9007199254740992", "9007199254740994")
  held <- c(held, paste0("-", held))
  sites <- number_sites()
  option <- number_site_is_option(sites)
  # An option has a range of its own, and names itself. In a vector, the
  # first element is one the argument takes.
  expected <- ifelse(
    option,
    paste("zutempo_range_error", vapply(sites, `[[`, "", "arg")),
    "zutempo_range_error 2"
  )
  exact <- "instant_from_epoch_nanoseconds x"
  expected[exact] <- "no error"
  for (inexact in c("9007199254740993", "-9007199254740993")) {
    got <- vapply(
      sites,
      function(site) {
        before <- if (length(site$values) > 1L) site$values[1L]
        number_site_error(site, int64_storage(c(before, inexact)))
      },
      ""
    )
    expect_identical(got, expected)
  }
  # A double holds the even neighbours, so they pass where the range allows.
  for (field in c("nanoseconds", "microseconds", "milliseconds", "seconds")) {
    value <- if (field == "seconds") held[c(1, 4)] else held
    as_int64 <- as_double <- list()
    as_int64[[field]] <- int64_storage(value)
    as_double[[field]] <- as.double(value)
    expect_identical(do.call(duration, as_int64), do.call(duration, as_double))
  }
  big <- c("1152921504606846976", "-9223372036854775807")
  expect_identical(
    duration(nanoseconds = int64_storage(big[1L])),
    duration(nanoseconds = 2^60)
  )
  # 2^63 - 1 is one from a double, and is not it.
  expect_error(
    duration(nanoseconds = int64_storage(big[2L])),
    class = "zutempo_range_error"
  )
})

test_that("integer64 limits of epoch milliseconds are those of a double", {
  end <- c("8640000000000000", "-8640000000000000")
  expect_identical(
    instant_from_epoch_milliseconds(int64_storage(end)),
    instant(c("+275760-09-13T00:00Z", "-271821-04-20T00:00Z"))
  )
  for (x in c("8640000000000001", "-8640000000000001")) {
    err <- expect_error(
      instant_from_epoch_milliseconds(int64_storage(c("0", x))),
      class = "zutempo_range_error"
    )
    expect_identical(err$index, 2)
  }
})

test_that("a zero-length or named integer64 gives what a double gives", {
  sites <- number_sites()
  sites <- sites[!number_site_is_option(sites)]
  expect_identical(
    number_site_calls(sites, function(values) int64_storage(character())),
    number_site_calls(sites, function(values) double())
  )
  named <- function(x) stats::setNames(x, letters[seq_along(x)])
  expect_identical(
    number_site_calls(sites, function(values) named(int64_storage(values))),
    number_site_calls(sites, function(values) named(as.double(values)))
  )
})

test_that("an integer64 option is one number, and not NA", {
  sites <- number_sites()
  sites <- sites[number_site_is_option(sites)]
  expected <- paste("zutempo_type_error", vapply(sites, `[[`, "", "arg"))
  names(expected) <- names(sites)
  for (bad in list(NA, c("5", "5"), character())) {
    got <- vapply(sites, number_site_error, "", number = int64_storage(bad))
    expect_identical(got, expected)
  }
  # Each side of the ends of the two ranges.
  round <- function(x) {
    temporal_until(
      plain_date("2026-01-01"),
      "2026-01-03",
      rounding_increment = int64_storage(x),
      rounding_mode = "ceil"
    )
  }
  expect_identical(round("1"), duration(days = 2))
  expect_error(round("0"), class = "zutempo_range_error")
  expect_error(round("-1"), class = "zutempo_range_error")
  expect_error(round("1000000001"), class = "zutempo_range_error")
  time <- plain_time("12:34:56.789123456")
  digits <- function(x) {
    format(time, fractional_second_digits = int64_storage(x))
  }
  expect_identical(digits("0"), "12:34:56")
  expect_identical(digits("9"), "12:34:56.789123456")
  expect_error(digits("-1"), class = "zutempo_range_error")
  expect_error(digits("10"), class = "zutempo_range_error")
})

test_that("a number of a class zutempo does not know is a type error (#183)", {
  sites <- number_sites()
  # An option's error names it.
  expected <- ifelse(
    number_site_is_option(sites),
    paste("zutempo_type_error", vapply(sites, `[[`, "", "arg")),
    "zutempo_type_error"
  )
  unknown <- unknown_numbers()
  for (name in names(unknown)) {
    got <- vapply(sites, number_site_error, "", number = unknown[[name]])
    expect_identical(got, expected, info = name)
  }
  # Base R's own, as fields: a constructor converts them on their own.
  date <- plain_date("2026-01-31")
  base <- list(
    Sys.Date(),
    Sys.time(),
    as.difftime(1, units = "secs"),
    factor("1"),
    I(Sys.Date()),
    structure(1, class = c("labelled", "Date")),
    structure(1, class = c("Date", "numeric")),
    date
  )
  for (x in base) {
    expect_error(temporal_with(date, day = x), class = "zutempo_type_error")
  }
})

test_that("classes whose storage is the number are numbers", {
  sites <- number_sites()
  expected <- number_site_calls(sites, function(values) 5)
  plain <- plain_numbers()
  for (name in names(plain)) {
    got <- number_site_calls(sites, function(values) plain[[name]])
    expect_identical(got, expected, info = name)
  }
})

test_that("a class's methods do not change how its number is read", {
  # As when its package is loaded.
  method <- function(x, ...) 2 * unclass(x)
  registerS3method("as.double", "ztp_doubled", method)
  registerS3method("as.numeric", "ztp_doubled", method)
  x <- structure(5, class = c("ztp_doubled", "numeric"))
  expect_identical(as.double(x), 10)
  expect_identical(duration(hours = x), duration(hours = 5))
  y <- structure(5, class = "ztp_doubled")
  expect_error(duration(hours = y), class = "zutempo_type_error")
})

test_that("the integer reader refuses what is neither integer64 nor text", {
  for (x in list(1, 1L, TRUE, NULL, complex(1))) {
    expect_error(
      .Call(zutempo:::C_ztp_r_integer_to_double, x, "x"),
      class = "zutempo_type_error"
    )
  }
  expect_error(
    .Call(zutempo:::C_ztp_r_integer_to_double, "1", 1),
    class = "zutempo_type_error"
  )
})
