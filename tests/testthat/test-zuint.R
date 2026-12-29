# Epoch nanoseconds as the integers of the zuint package (design 6.9).
# zuint is only suggested, so a test that makes a value of it skips without
# it; the tests of what happens then run everywhere.

test_that("epoch_nanoseconds(type = \"int128\") is the exact integer", {
  skip_if_not_installed("zuint")
  # The expected integers come from zuint's arithmetic, not from text.
  one <- zuint::int128(1)
  two63 <- zuint::int128(2)^63
  two64 <- zuint::int128(2)^64
  end <- zuint::int128(864) * zuint::int128(10)^19
  cases <- list(
    list("1970-01-01T00:00Z", one - one),
    list("1970-01-01T00:00:00.000000001Z", one),
    list("1969-12-31T23:59:59.999999999Z", -one),
    # Either side of 2^63 and 2^64, and the same before 1970.
    list("2262-04-11T23:47:16.854775807Z", two63 - one),
    list("2262-04-11T23:47:16.854775808Z", two63),
    list("2262-04-11T23:47:16.854775809Z", two63 + one),
    list("1677-09-21T00:12:43.145224193Z", -two63 + one),
    list("1677-09-21T00:12:43.145224192Z", -two63),
    list("1677-09-21T00:12:43.145224191Z", -two63 - one),
    list("2554-07-21T23:34:33.709551615Z", two64 - one),
    list("2554-07-21T23:34:33.709551616Z", two64),
    list("2554-07-21T23:34:33.709551617Z", two64 + one),
    list("1385-06-12T00:25:26.290448384Z", -two64),
    list("1385-06-12T00:25:26.290448383Z", -two64 - one),
    # Both ends of the range.
    list("+275760-09-13T00:00Z", end),
    list("+275760-09-12T23:59:59.999999999Z", end - one),
    list("-271821-04-20T00:00Z", -end),
    list("-271821-04-20T00:00:00.000000001Z", -end + one)
  )
  strings <- vapply(cases, function(case) case[[1L]], "")
  expected <- do.call(c, lapply(cases, function(case) case[[2L]]))
  x <- instant(strings)
  expect_identical(epoch_nanoseconds(x, type = "int128"), expected)
  expect_identical(
    epoch_nanoseconds(
      temporal_to_zoned_date_time_iso(x[1:3], "+05:30"),
      type = "int128"
    ),
    expected[1:3]
  )
  expect_identical(instant_from_epoch_nanoseconds(expected), x)
})

test_that("epoch nanoseconds are text unless int128 is asked for", {
  # Also with zuint loaded: what is installed never changes the result.
  if (requireNamespace("zuint", quietly = TRUE)) {
    expect_true(isNamespaceLoaded("zuint"))
  }
  x <- instant(c("2262-04-11T23:47:16.854775808Z", NA))
  expect_identical(epoch_nanoseconds(x), c("9223372036854775808", NA))
  expect_identical(
    epoch_nanoseconds(x, type = "character"),
    c("9223372036854775808", NA)
  )
  z <- temporal_to_zoned_date_time_iso(x, "UTC")
  expect_identical(epoch_nanoseconds(z), c("9223372036854775808", NA))
})

test_that("random instants agree with their stored parts as int128", {
  skip_if_not_installed("zuint")
  withr::local_seed(182)
  n <- 500
  seconds <- round(runif(n, -8.64e12, 8.64e12 - 1))
  ns <- floor(runif(n, 0, 1e9))
  x <- temporal_add(
    instant_from_epoch_milliseconds(seconds * 1000),
    duration(nanoseconds = ns)
  )
  expected <- zuint::int128(seconds) * zuint::int128(1e9) + zuint::int128(ns)
  got <- epoch_nanoseconds(x, type = "int128")
  expect_identical(got, expected)
  expect_identical(instant_from_epoch_nanoseconds(got), x)
})

test_that("instant_from_epoch_nanoseconds() reads each zuint integer exactly", {
  skip_if_not_installed("zuint")
  # No double holds this number, so a detour through one is seen, and so is
  # the warning zuint gives for it.
  digits <- "1767225600123456789"
  expected <- instant("2026-01-01T00:00:00.123456789Z")
  for (make in list(
    zuint::int64,
    zuint::uint64,
    zuint::int128,
    zuint::uint128
  )) {
    x <- make(digits)
    expect_silent(got <- instant_from_epoch_nanoseconds(x))
    expect_identical(got, expected, info = class(x)[1L])
    # The type's own NA, which is a number in its storage.
    expect_identical(
      instant_from_epoch_nanoseconds(make(c("1", NA))),
      instant(c("1970-01-01T00:00:00.000000001Z", NA)),
      info = class(x)[1L]
    )
    expect_identical(
      instant_from_epoch_nanoseconds(make(character())),
      instant(character()),
      info = class(x)[1L]
    )
  }
})

test_that("reading a zuint vector loads zuint, which holds its methods", {
  skip_if_not_installed("zuint")
  # As for a vector read from a file. In a new session as.character() has no
  # method for it, and the NA, which is stored as -0, was read as 1970.
  # Unloading leaves the methods in this session, so look at the namespace.
  x <- zuint::int64(c("1767225600123456789", NA))
  unloadNamespace("zuint")
  withr::defer(loadNamespace("zuint"))
  expect_false(isNamespaceLoaded("zuint"))
  got <- instant_from_epoch_nanoseconds(x)
  expect_true(isNamespaceLoaded("zuint"))
  expect_identical(got, instant(c("2026-01-01T00:00:00.123456789Z", NA)))
})

test_that("a zuint integer outside an instant's range is a range error", {
  skip_if_not_installed("zuint")
  end <- zuint::int128(864) * zuint::int128(10)^19
  one <- zuint::int128(1)
  expect_identical(
    instant_from_epoch_nanoseconds(c(-end, end)),
    instant(c("-271821-04-20T00:00Z", "+275760-09-13T00:00Z"))
  )
  too_big <- list(
    c(end, end + one),
    c(end, -end - one),
    zuint::uint128(c("0", "8640000000000000000001")),
    # Beyond int128: refused, not NA.
    zuint::uint128(c("0", "340282366920938463463374607431768211454"))
  )
  for (x in too_big) {
    err <- expect_error(
      instant_from_epoch_nanoseconds(x),
      class = "zutempo_range_error"
    )
    expect_identical(err$index, 2)
  }
})

test_that("int128 results have no names and keep NA and length", {
  skip_if_not_installed("zuint")
  x <- instant(c("1970-01-01T00:00:01Z", NA))
  got <- epoch_nanoseconds(x, type = "int128")
  expect_identical(got, zuint::int128(c(1e9, NA)))
  expect_identical(is.na(got), c(FALSE, TRUE))
  expect_identical(
    epoch_nanoseconds(x[0], type = "int128"),
    zuint::int128(character())
  )
  # Names are dropped both ways, as they are for text.
  text <- c(a = "1", b = "2")
  expect_identical(
    instant_from_epoch_nanoseconds(zuint::int128(text)),
    instant_from_epoch_nanoseconds(text)
  )
})

test_that("epoch nanoseconds as int128 ignore the session's number options", {
  skip_if_not_installed("zuint")
  withr::local_options(OutDec = ",", scipen = -5, digits = 3)
  withr::local_locale(LC_COLLATE = "C", LC_CTYPE = "C")
  x <- instant("2026-01-01T00:00:00.123456789Z")
  got <- epoch_nanoseconds(x, type = "int128")
  expect_identical(
    got,
    zuint::int128(1767225600) * zuint::int128(1e9) + zuint::int128(123456789)
  )
  expect_identical(instant_from_epoch_nanoseconds(got), x)
})

test_that("without zuint its integers are a type error, both ways", {
  # Where zuint is not installed this is the real check, not a mock.
  if (requireNamespace("zuint", quietly = TRUE)) {
    local_mocked_bindings(ztp_has_zuint = function() FALSE)
  }
  x <- instant("1970-01-01T00:00:01Z")
  err <- expect_error(
    epoch_nanoseconds(x, type = "int128"),
    class = "zutempo_type_error"
  )
  expect_identical(err$option, "type")
  expect_error(
    epoch_nanoseconds(
      temporal_to_zoned_date_time_iso(x, "UTC"),
      type = "int128"
    ),
    class = "zutempo_type_error"
  )
  expect_identical(epoch_nanoseconds(x), "1000000000")
  # The storage of a zuint vector read from a file: an int64 NA is the
  # double -0, and an int128 is a complex number.
  stored <- list(
    structure(-0, class = c("zu_int64", "integer64")),
    structure(5e-324, class = "zu_uint64"),
    structure(complex(real = 5e-324, imaginary = 0), class = "zu_int128"),
    structure(complex(real = 5e-324, imaginary = 0), class = "zu_uint128")
  )
  for (x in stored) {
    expect_error(
      instant_from_epoch_nanoseconds(x),
      class = "zutempo_type_error",
      info = class(x)[1L]
    )
  }
})

test_that("a `type` that is not one of the two is a type error", {
  x <- instant("1970-01-01T00:00:01Z")
  bad <- list("int64", "integer", "", NA_character_, NULL, 1, character(), TRUE)
  bad <- c(bad, list(c("character", "int128")))
  for (type in bad) {
    err <- expect_error(
      epoch_nanoseconds(x, type = type),
      class = "zutempo_type_error"
    )
    expect_identical(err$option, "type")
  }
  # A choice that is not named would otherwise be ignored and give text.
  expect_error(epoch_nanoseconds(x, "int128"), class = "zutempo_type_error")
  expect_error(
    epoch_nanoseconds(x, tpye = "int128"),
    class = "zutempo_type_error"
  )
  z <- temporal_to_zoned_date_time_iso(x, "UTC")
  expect_error(epoch_nanoseconds(z, "int128"), class = "zutempo_type_error")
})
