test_that("subsetting, combining and repeating keep the class", {
  for (x in plain_values()) {
    cls <- class(x)
    what <- cls[1L]
    expect_identical(class(x[1:2]), cls, info = what)
    expect_identical(class(x[[2]]), cls, info = what)
    expect_identical(class(c(x[1], x[2])), cls, info = what)
    expect_identical(c(x[1], x[2]), x[1:2], info = what)
    expect_identical(c(x[1], NA), x[c(1, 3)], info = what)
    expect_identical(class(rep(x[1], 3)), cls, info = what)
    expect_identical(class(rev(x)), cls, info = what)
    expect_identical(rev(rev(x)), x, info = what)
    expect_identical(class(unique(c(x, x))), cls, info = what)
    expect_identical(unique(c(x, x)), x, info = what)
    expect_identical(is.na(x), c(FALSE, FALSE, TRUE), info = what)
    expect_identical(length(x[0]), 0L, info = what)
    expect_identical(class(x[0]), cls, info = what)
  }
})

test_that("assignment and length<- keep the class", {
  for (x in plain_values()) {
    cls <- class(x)
    what <- cls[1L]
    y <- x
    y[3] <- x[1]
    expect_identical(y[3], x[1], info = what)
    y[[2]] <- x[1]
    expect_identical(y[2], x[1], info = what)
    y[1] <- NA
    expect_true(is.na(y[1]), info = what)
    length(y) <- 5
    expect_identical(class(y), cls, info = what)
    expect_true(is.na(y[5]), info = what)
  }
})

test_that("assigning or combining another class is a type error", {
  for (x in plain_values()) {
    what <- class(x)[1L]
    y <- x
    expect_error(y[1] <- 5, class = "zutempo_type_error", info = what)
    expect_error(c(x, 1), class = "zutempo_type_error", info = what)
  }
  expect_error(
    c(plain_date("2026-01-31"), plain_time("12:00")),
    class = "zutempo_type_error"
  )
})

test_that("sorting is chronological", {
  d <- plain_date(c("2026-02-01", "2026-01-31", NA, "1900-01-01"))
  expect_identical(
    sort(d),
    plain_date(c("1900-01-01", "2026-01-31", "2026-02-01"))
  )
  expect_identical(order(d), c(4L, 2L, 1L, 3L))
  t <- plain_time(c("12:30", "00:00:00.000000001", "23:59"))
  expect_identical(sort(t, decreasing = TRUE), t[c(3, 1, 2)])
})

test_that("printing, format and as.character agree", {
  x <- plain_date(c("2026-01-31", NA))
  expect_identical(format(x), c("2026-01-31", NA))
  expect_identical(as.character(x), format(x))
  out <- capture.output(print(x))
  expect_match(out[1], "<zutempo_plain_date\\[2\\]>", fixed = FALSE)
  expect_match(out[2], "2026-01-31", fixed = TRUE)
  expect_identical(
    capture.output(print(plain_time()[0])),
    "<zutempo_plain_time[0]>"
  )
})

test_that("data frames hold each class and survive rbind and saveRDS", {
  d <- plain_date(c("2026-01-31", NA))
  t <- plain_time(c("12:30", "00:00"))
  dt <- plain_date_time(c("2026-01-31T12:30", NA))
  ym <- plain_year_month(c("2026-01", NA))
  md <- plain_month_day(c("01-31", NA))
  df <- data.frame(d = d, t = t, dt = dt, ym = ym, md = md)
  expect_identical(df$d, d)
  expect_identical(df$dt, dt)
  expect_identical(df$ym, ym)
  expect_identical(df$md, md)
  both <- rbind(df, df)
  expect_identical(both$d, c(d, d))
  expect_identical(both$dt, c(dt, dt))
  out <- capture.output(print(df))
  expect_match(
    out[2],
    "2026-01-31 12:30:00 2026-01-31T12:30:00 2026-01 01-31",
    fixed = TRUE
  )
  path <- withr::local_tempfile(fileext = ".rds")
  saveRDS(df, path)
  expect_identical(readRDS(path), df)
})

test_that("vctrs slices, combines and casts the classes", {
  skip_if_not_installed("vctrs")
  d <- plain_date(c("2026-01-31", "2026-02-01", NA))
  expect_identical(vctrs::vec_slice(d, 2:3), d[2:3])
  expect_identical(vctrs::vec_c(d[1], d[2]), d[1:2])
  expect_identical(vctrs::vec_ptype_abbr(d), "pl_date")
  dt <- plain_date_time(c("2026-01-31T12:30", NA))
  expect_identical(vctrs::vec_slice(dt, 1), dt[1])
  expect_identical(
    vctrs::vec_rbind(data.frame(x = dt), data.frame(x = dt))$x,
    c(dt, dt)
  )
  expect_identical(vctrs::vec_cast(d, d), d)
  expect_error(
    vctrs::vec_c(d, plain_time("12:00")),
    class = "vctrs_error_incompatible_type"
  )
})

test_that("pillar prints the classes in a tibble-like column", {
  skip_if_not_installed("pillar")
  x <- plain_date_time(c("2026-01-31T12:30", NA))
  shaft <- pillar::pillar_shaft(x)
  expect_s3_class(shaft, "pillar_shaft")
  out <- format(shaft, width = 30)
  expect_match(as.character(out)[1], "2026-01-31T12:30:00", fixed = TRUE)
  expect_identical(pillar::type_sum(plain_time()), "pl_time")
})

test_that("accessors fall back to the function they mask", {
  env <- new.env()
  env$year <- function(x, ...) "masked year"
  attach(env, name = "local:zutempo_test", warn.conflicts = FALSE)
  withr::defer(detach("local:zutempo_test"))
  # Call the generic by its namespace: the attached environment sits in
  # front of the package on the search path.
  expect_identical(zutempo::year(structure(1, class = "other")), "masked year")
  expect_identical(zutempo::year(plain_date("2026-01-31")), 2026L)
})

test_that("accessors fall back to a masked S3 generic without recursing (#151)", {
  # lubridate's year() is a generic with its own methods. Called from
  # inside zutempo, its dispatch found zutempo's year.default first and
  # recursed until the C stack overflowed.
  env <- new.env(parent = globalenv())
  env$year <- function(x) UseMethod("year")
  environment(env$year) <- env
  # A methods table, as a package namespace has: S3 lookup skips the
  # attached environments between the global and base environments.
  env$.packageName <- "zutempo_generic"
  env$.__S3MethodsTable__. <- new.env(parent = baseenv())
  method <- function(x) "their year"
  environment(method) <- env
  assign("year.Date", method, envir = env$.__S3MethodsTable__.)
  attach(env, name = "local:zutempo_generic", warn.conflicts = FALSE)
  withr::defer(detach("local:zutempo_generic"))
  expect_identical(zutempo::year(as.Date("2026-03-07")), "their year")
  expect_error(zutempo::year("2026-03-07"), "no applicable method")
  expect_identical(zutempo::year(plain_date("2026-01-31")), 2026L)
})

test_that("months() on a base object gives base R's error (#151)", {
  # base::months() is a generic too: zutempo's default reached it and its
  # dispatch came back to zutempo's default.
  expect_error(zutempo::months(1), "no applicable method")
  expect_error(
    zutempo::months(as.difftime(1, units = "days")),
    "no applicable method"
  )
  expect_identical(zutempo::months(as.Date("2026-03-07")), "March")
})

test_that("instants print and convert to character", {
  x <- instant(c("2026-01-31T12:30Z", NA))
  expect_identical(as.character(x), c("2026-01-31T12:30:00Z", NA))
  expect_identical(format(x), as.character(x))
  out <- capture.output(print(x))
  expect_identical(out[1], "<zutempo_instant[2]>")
  expect_match(out[2], "2026-01-31T12:30:00Z", fixed = TRUE)
})

test_that("durations keep their fields through the base methods", {
  d <- duration(c("PT1H", NA, "P1D"))
  expect_true(anyNA(d))
  expect_false(anyNA(d[c(1, 3)]))
  expect_identical(is.na(d), c(FALSE, TRUE, FALSE))
  expect_null(names(d))
  # Element names would rename the ten fields.
  y <- d
  expect_error(names(y) <- c("a", "b", "c"), class = "zutempo_type_error")
  expect_identical(y, d)
  names(y) <- NULL
  expect_identical(y, d)
  expect_identical(as.list(d), list(d[1], d[2], d[3]))
  expect_identical(class(as.list(d)[[1]]), class(d))
  expect_identical(rep(d[1], 2), c(d[1], d[1]))
  expect_identical(d[[3]], d[3])
  y[[2]] <- d[1]
  expect_identical(y[2], d[1])
  length(y) <- 4
  expect_identical(class(y), class(d))
  expect_true(is.na(y[4]))
  expect_identical(as.character(d), c("PT1H", NA, "P1D"))
  expect_identical(unique(c(d, d)), d)
  out <- capture.output(print(d))
  expect_identical(out[1], "<zutempo_duration[3]>")
})

test_that("an accessor with nothing to fall back to is a type error", {
  expect_error(
    nanosecond(structure(1, class = "zutempo_nothing")),
    class = "zutempo_type_error"
  )
})

test_that("an accessor does not fall back to its own generic", {
  env <- new.env()
  env$year <- zutempo::year
  attach(env, name = "local:zutempo_own", warn.conflicts = FALSE)
  withr::defer(detach("local:zutempo_own"))
  expect_error(
    zutempo::year(structure(1, class = "zutempo_nothing")),
    class = "zutempo_type_error"
  )
})

test_that("assigning a typed NA keeps the class's storage (#154)", {
  values <- list(
    plain_date = plain_date(c("2026-03-07", "2026-03-08")),
    plain_time = plain_time(c("12:00", "13:00")),
    plain_date_time = plain_date_time(c(
      "2026-03-07T12:00",
      "2026-03-08T13:00"
    )),
    plain_year_month = plain_year_month(c("2026-03", "2026-04")),
    plain_month_day = plain_month_day(c("03-07", "03-08")),
    instant = instant(c("2026-03-07T12:00Z", "2026-03-08T13:00Z"))
  )
  nas <- list(NA, NA_integer_, NA_real_, NA_character_, NA_complex_)
  for (name in names(values)) {
    x <- values[[name]]
    for (na in nas) {
      y <- x
      y[1] <- na
      expect_identical(typeof(unclass(y)), typeof(unclass(x)), label = name)
      expect_identical(is.na(y), c(TRUE, FALSE), label = name)
      expect_identical(y[2], x[2], label = name)
      z <- x
      z[[2]] <- na
      expect_identical(is.na(z), c(FALSE, TRUE), label = name)
      expect_identical(typeof(unclass(z)), typeof(unclass(x)), label = name)
    }
    expect_error(
      {
        y <- x
        y[1] <- list(NA)
      },
      class = "zutempo_type_error"
    )
  }
})

test_that("constructors refuse fields beside a value they would ignore (#155)", {
  with_tzdir(tz_fixture_dir("slim"), {
    e <- "zutempo_type_error"
    expect_error(duration("P1D", days = 5), class = e)
    expect_error(duration(duration("P1D"), 5), class = e)
    expect_error(
      duration(as.difftime(1, units = "secs"), months = 1),
      class = e
    )
    expect_error(plain_time("12:00", minute = 30), class = e)
    expect_error(plain_time(plain_time("12:00"), 1), class = e)
    expect_error(plain_date_time("2026-03-07T12:00", hour = 5), class = e)
    expect_error(plain_date_time(as.Date("2026-03-07"), hour = 5), class = e)
    expect_error(
      plain_date_time(plain_date("2026-03-07"), nanosecond = 5),
      class = e
    )
    ct <- as.POSIXct("2026-03-07 12:00", tz = "UTC")
    expect_error(plain_date_time(ct, hour = 1), class = e)
    expect_error(zoned_date_time(ct, hour = 5), class = e)
    expect_error(zoned_date_time(ct, offset_string = "+01:00"), class = e)
    expect_error(zoned_date_time("2026-03-07T12:00[UTC]", hour = 5), class = e)
    expect_error(
      zoned_date_time("2026-03-07T12:00[UTC]", offset_string = "+05:00"),
      class = e
    )
    z <- zoned_date_time("2026-03-07T12:00[UTC]")
    expect_error(zoned_date_time(z, time_zone = "Asia/Tokyo"), class = e)
    expect_error(zoned_date_time(z, minute = 1), class = e)
    # Options and the arguments the value uses are still accepted.
    expect_identical(duration("P1D"), duration(days = 1))
    expect_identical(
      zoned_date_time(ct, time_zone = "Asia/Tokyo"),
      temporal_with_time_zone(zoned_date_time(ct), "Asia/Tokyo")
    )
    expect_identical(plain_time("12:00", overflow = "reject"), plain_time(12))
    expect_identical(
      zoned_date_time("2026-03-07T12:00+00:00[Europe/Lisbon]", offset = "use"),
      zoned_date_time("2026-03-07T12:00[Europe/Lisbon]")
    )
  })
})

test_that("a NULL field in temporal_with() is a type error on every type (#169)", {
  values <- list(
    list(plain_date("2026-03-07"), "year"),
    list(plain_time("12:00"), "millisecond"),
    list(plain_date_time("2026-03-07T12:00"), "hour"),
    list(plain_year_month("2026-03"), "year"),
    list(plain_month_day("03-07"), "day"),
    list(zoned_date_time("2026-03-07T12:00[UTC]"), "hour"),
    list(duration("PT1H"), "years")
  )
  for (v in values) {
    args <- stats::setNames(list(NULL), v[[2]])
    expect_error(
      do.call(temporal_with, c(list(v[[1]]), args)),
      class = "zutempo_type_error",
      label = class(v[[1]])[1L]
    )
  }
})

test_that("accessors return their documented type at length 0 and for NA (#169)", {
  expect_identical(month_code(plain_date(character())), character())
  expect_identical(month_code(plain_year_month(character())), character())
  expect_identical(month_code(plain_month_day(character())), character())
  expect_identical(days_in_year(plain_year_month(NA)), NA_integer_)
  expect_identical(days_in_year(plain_year_month("2024-01")), 366L)
})

test_that("names on a zoned_date_time() are refused, not lost (#169)", {
  z <- zoned_date_time(c("2026-03-07T12:00[UTC]", "2026-03-08T12:00[UTC]"))
  y <- z
  expect_error(names(y) <- c("p", "q"), class = "zutempo_type_error")
  expect_identical(y, z)
  names(y) <- NULL
  expect_identical(y, z)
})

test_that("the parse_errors attribute is dropped when the value changes (#169)", {
  r <- zutempo_parse(c("2026-03-07", "x"), "plain_date")
  expect_identical(nrow(zutempo_parse_errors(r)), 1L)
  # Changed, it is no longer a value zutempo_parse() returned.
  r[2] <- plain_date("2026-01-01")
  expect_null(zutempo_parse_errors(r))
})
