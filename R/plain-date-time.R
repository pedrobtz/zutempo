#' Calendar dates with clock times: Temporal's PlainDateTime
#'
#' A `plain_date_time()` is a calendar date in the ISO 8601 calendar with a
#' time of day to the nanosecond and no time zone, stored as a complex
#' vector whose real part is the epoch day and whose imaginary part is the
#' nanoseconds of day. The constructor is
#' `Temporal.PlainDateTime` and `Temporal.PlainDateTime.from()` in one: it
#' reads fields, strings or another zutempo value.
#'
#' Values may lie up to a day beyond the range of a `plain_date()`, from
#' just after -271821-04-19T00:00 to the end of +275760-09-13. A result
#' outside that range is a `zutempo_range_error`, never `NA`.
#'
#' @param year The year, or a string in ISO 8601 form
#'   (`"2026-01-31T12:30:45.5"`, a date alone for midnight, an offset is
#'   ignored and `Z` is rejected), or a `plain_date_time()`, `plain_date()`
#'   (for midnight), `zoned_date_time()`, `Date` (for midnight), `POSIXct`
#'   or `POSIXlt` value to convert. A zoned or `POSIXt` value gives its
#'   wall-clock time in its own zone.
#' @param month,day The month (1 to 12) and day of the month, when `year`
#'   is a number. `month` may be replaced by `month_code`.
#' @param hour,minute,second,millisecond,microsecond,nanosecond The time
#'   fields, 0 by default.
#' @param ... Must be empty.
#' @param month_code The month as `"M01"` to `"M12"`, instead of `month`.
#' @param overflow `"constrain"` (the default) clamps each field to its
#'   range, `"reject"` raises a `zutempo_range_error`.
#' @param x,y `plain_date_time()` values or strings, for
#'   `plain_date_time_compare()`.
#' @return A `plain_date_time()` vector; `plain_date_time_compare()`
#'   returns an integer vector of -1, 0 and 1.
#' @examples
#' plain_date_time("2026-01-31T12:30:45.5")
#' plain_date_time(2026, 1, 31, 12, 30)
#' plain_date_time(plain_date("2026-01-31"))
#' plain_date_time_compare("2026-01-31T12:30", "2026-01-31T12:31")
#' @eval ztp_doc_members("PlainDateTime")
#' @export
plain_date_time <- function(
  year,
  month = NULL,
  day = NULL,
  hour = 0,
  minute = 0,
  second = 0,
  millisecond = 0,
  microsecond = 0,
  nanosecond = 0,
  ...,
  month_code = NULL,
  overflow = "constrain"
) {
  ztp_check_dots_empty(...)
  ov <- ztp_overflow_code(overflow)
  given <- ztp_given_fields(
    match.call(),
    c(
      "month",
      "day",
      "hour",
      "minute",
      "second",
      "millisecond",
      "microsecond",
      "nanosecond",
      "month_code"
    )
  )
  if (missing(year)) {
    stop_zutempo("`year` is required", kind = "type")
  }
  if (inherits(year, "zutempo_plain_date_time")) {
    ztp_refuse_fields(given, "year")
    return(year)
  }
  if (inherits(year, "zutempo_plain_date")) {
    ztp_refuse_fields(given, "year")
    return(temporal_to_plain_date_time(year))
  }
  # ToTemporalDateTime reads a zoned value's wall clock.
  if (inherits(year, "zutempo_zoned_date_time")) {
    ztp_refuse_fields(given, "year")
    return(temporal_to_plain_date_time(year))
  }
  if (
    ztp_is_bare_na(year) &&
      is.null(month) &&
      is.null(day) &&
      is.null(month_code)
  ) {
    return(plain_date_time(rep(NA_character_, length(year))))
  }
  if (is.character(year)) {
    ztp_refuse_fields(given, "year")
    return(new_plain_date_time(.Call(C_ztp_r_plain_date_time_parse, year)))
  }
  if (inherits(year, "POSIXt")) {
    ztp_refuse_fields(given, "year")
    return(temporal_to_plain_date_time(zoned_date_time(year)))
  }
  if (inherits(year, "Date")) {
    ztp_refuse_fields(given, "year")
    return(temporal_to_plain_date_time(ztp_plain_date_from_date(year)))
  }
  if (!ztp_is_field_like(year)) {
    stop_zutempo(
      sprintf(
        "cannot make a plain_date_time from an object of class %s",
        class(year)[1L]
      ),
      kind = "type"
    )
  }
  date <- ztp_date_fields(year, month, day, month_code)
  time <- ztp_time_fields(
    hour,
    minute,
    second,
    millisecond,
    microsecond,
    nanosecond
  )
  fields <- ztp_recycle(c(date, time))
  new_plain_date_time(ztp_date_time_from_fields(fields, ov))
}

# CreateTemporalDateTime from recycled fields, read by name.
ztp_date_time_from_fields <- function(fields, ov) {
  do.call(
    .Call,
    c(
      list(C_ztp_r_plain_date_time_from_fields),
      unname(fields[ztp_date_time_field_names]),
      list(ov)
    )
  )
}

# The fields of `local`, a plain date-time, with the ones given in `fields`
# replaced: CalendarMergeFields for the date, then the time fields.
ztp_merge_date_time_fields <- function(local, fields) {
  current <- list(
    year = as.double(ztp_date_time_field(local, "year")),
    month = as.double(ztp_date_time_field(local, "month")),
    day = as.double(ztp_date_time_field(local, "day"))
  )
  date <- ztp_merge_date_fields(
    current,
    fields[intersect(names(fields), c("year", "month", "month_code", "day"))]
  )
  time <- lapply(ztp_time_field_names, function(f) {
    as.double(ztp_date_time_field(local, f))
  })
  names(time) <- ztp_time_field_names
  for (f in intersect(names(fields), ztp_time_field_names)) {
    time[[f]] <- ztp_as_field(fields[[f]], f)
  }
  c(date, time)
}

ztp_as_plain_date_time <- function(x) {
  if (inherits(x, "zutempo_plain_date_time")) x else plain_date_time(x)
}

#' @rdname plain_date_time
#' @export
plain_date_time_compare <- function(x, y) {
  ztp_compare_complex(ztp_as_plain_date_time(x), ztp_as_plain_date_time(y))
}

#' @rdname temporal_with
#' @export
temporal_with.zutempo_plain_date_time <- function(
  x,
  ...,
  overflow = "constrain"
) {
  fields <- ztp_partial_fields(
    list(...),
    c("year", "month", "month_code", "day", ztp_time_field_names)
  )
  ov <- ztp_overflow_code(overflow)
  merged <- ztp_recycle(ztp_merge_date_time_fields(x, fields))
  new_plain_date_time(ztp_date_time_from_fields(merged, ov))
}

#' @rdname temporal_with
#' @export
temporal_with_plain_time.zutempo_plain_date_time <- function(x, time = NULL) {
  ns <- ztp_time_or_midnight(time)
  args <- ztp_recycle(list(ztp_date_time_days(x), ns))
  new_plain_date_time(.Call(
    C_ztp_r_plain_date_time_combine,
    args[[1L]],
    args[[2L]]
  ))
}

#' @rdname temporal_with
#' @export
temporal_with_calendar.zutempo_plain_date_time <- function(x, calendar) {
  ztp_check_calendar(calendar)
  x
}

#' @rdname temporal_to_plain_date
#' @export
temporal_to_plain_date.zutempo_plain_date_time <- function(x, ...) {
  ztp_check_dots_empty(...)
  new_plain_date(ztp_date_time_days(x))
}

#' @rdname temporal_to_plain_date
#' @export
temporal_to_plain_time.zutempo_plain_date_time <- function(x) {
  new_plain_time(ztp_date_time_ns(x))
}

#' @rdname temporal_equals
#' @export
temporal_equals.zutempo_plain_date_time <- function(x, other) {
  plain_date_time_compare(x, other) == 0L
}

#' @rdname temporal_round
#' @export
temporal_round.zutempo_plain_date_time <- function(
  x,
  smallest_unit = NULL,
  rounding_increment = 1,
  rounding_mode = "halfExpand",
  ...
) {
  ztp_check_dots_empty(...)
  if (is.null(smallest_unit)) {
    ztp_option_required("smallest_unit")
  }
  opts <- ztp_round_options(
    smallest_unit,
    rounding_increment,
    rounding_mode,
    allow_day = TRUE
  )
  new_plain_date_time(.Call(
    C_ztp_r_plain_date_time_round,
    unclass(x),
    opts[["increment"]],
    opts[["unit"]],
    opts[["mode"]]
  ))
}

#' @rdname temporal_to_string
#' @export
temporal_to_string.zutempo_plain_date_time <- function(
  x,
  ...,
  fractional_second_digits = "auto",
  smallest_unit = NULL,
  rounding_mode = "trunc",
  calendar_name = "auto"
) {
  ztp_check_dots_empty(...)
  show <- ztp_show_calendar_code(calendar_name)
  p <- ztp_precision_record(
    fractional_second_digits,
    smallest_unit,
    rounding_mode
  )
  v <- unclass(x)
  if (ztp_needs_rounding(p)) {
    v <- .Call(
      C_ztp_r_plain_date_time_round,
      v,
      p[["increment"]],
      p[["unit"]],
      p[["mode"]]
    )
  }
  .Call(C_ztp_r_plain_date_time_format, v, p[["precision"]], show)
}
