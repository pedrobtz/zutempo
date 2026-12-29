#' Durations: Temporal's Duration
#'
#' A `duration()` is a length of time in ten fields, years to nanoseconds,
#' each a float64-representable integer as Temporal defines them, stored as
#' a list of ten double vectors. All fields share one sign.
#' Years, months and weeks are calendar units: operations that need their
#' length take `relative_to`, a date, and fail without it.
#'
#' @param years The years, or a string in ISO 8601 form
#'   (`"P1Y2M3DT4H5M6.789S"`, a fraction only on the smallest unit
#'   present), a `duration()` to return as is, or a `difftime`, whose exact
#'   seconds become seconds and nanoseconds.
#' @param months,weeks,days,hours,minutes,seconds,milliseconds,microseconds,nanoseconds
#'   The remaining fields, 0 by default. A 64-bit integer that no double
#'   equals, possible only beyond 2^53, is a `zutempo_range_error`: split it
#'   into larger units first.
#' @param ... Must be empty.
#' @param x,y `duration()` values or strings, for `duration_compare()`.
#' @param relative_to A `plain_date()`, `plain_date_time()`,
#'   `zoned_date_time()` or a string one of them reads (a zone in brackets
#'   makes it zoned): the start the calendar units are counted from; with a
#'   zoned value, days follow the zone. Required when either duration has
#'   years, months or weeks.
#' @return A `duration()` vector; `duration_compare()` returns an integer
#'   vector of -1, 0 and 1.
#' @section In data frames:
#' A `duration()` is a list of ten fields, so base R's data frame code,
#' which treats a list column as something other than a vector, does not
#' reach it everywhere. `na.omit()` keeps rows with a missing duration,
#' `complete.cases()` fails, and growing a data frame by assigning past its
#' last row (`df[n + 1, ] <- ...`) or assigning one duration into a cell
#' (`df[i, "d"] <- ...`) is an error. Use `df[!is.na(df$d), ]`, `rbind()`
#' and `df$d[i] <- ...` instead. Data frames made by `tibble::tibble()`,
#' and the tools built on `vctrs`, handle a duration column as one vector.
#' @examples
#' duration("P1Y2M3DT4H5M6.789S")
#' duration(hours = 25)
#' duration(milliseconds = 2^53 + 2)
#' duration_compare("PT1H", "PT60M")
#' duration_compare("P1M", "P30D", relative_to = "2026-02-01")
#' @eval ztp_doc_members("Duration")
#' @export
duration <- function(
  years = 0,
  months = 0,
  weeks = 0,
  days = 0,
  hours = 0,
  minutes = 0,
  seconds = 0,
  milliseconds = 0,
  microseconds = 0,
  nanoseconds = 0,
  ...
) {
  ztp_check_dots_empty(...)
  given <- ztp_given_fields(
    match.call(),
    c(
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
  )
  if (inherits(years, "zutempo_duration")) {
    ztp_refuse_fields(given, "years")
    return(years)
  }
  if (is.character(years)) {
    ztp_refuse_fields(given, "years")
    return(new_duration(.Call(C_ztp_r_duration_parse, years)))
  }
  if (inherits(years, "difftime")) {
    ztp_refuse_fields(given, "years")
    parts <- ztp_difftime_parts(years)
    return(duration(
      seconds = parts[["seconds"]],
      nanoseconds = parts[["nanoseconds"]]
    ))
  }
  if (!ztp_is_field_like(years)) {
    stop_zutempo(
      sprintf(
        "cannot make a duration from an object of class %s",
        class(years)[1L]
      ),
      kind = "type"
    )
  }
  fields <- list(
    years,
    months,
    weeks,
    days,
    hours,
    minutes,
    seconds,
    milliseconds,
    microseconds,
    nanoseconds
  )
  fields <- Map(ztp_as_field, fields, ztp_duration_fields)
  names(fields) <- ztp_duration_fields
  new_duration(.Call(C_ztp_r_duration_create, ztp_recycle(fields)))
}

ztp_duration_fields <- c(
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

new_duration <- function(fields = ztp_empty_duration_fields()) {
  structure(fields, class = "zutempo_duration")
}

ztp_empty_duration_fields <- function() {
  out <- rep(list(double()), 10L)
  names(out) <- ztp_duration_fields
  out
}

# ToTemporalDuration: a duration, or a string that reads as one. A bare
# number is a type error, as in Temporal.
ztp_as_duration <- function(x) {
  if (inherits(x, "zutempo_duration")) {
    return(x)
  }
  if (ztp_is_bare_na(x)) {
    x <- rep(NA_character_, length(x))
  }
  if (!is.character(x)) {
    stop_zutempo(
      sprintf(
        "expected a duration() or a string, not an object of class %s",
        class(x)[1L]
      ),
      kind = "type"
    )
  }
  duration(x)
}

# A duration list without its class, recycled to length n.
ztp_duration_data <- function(x, n) {
  data <- unclass(x)
  if (length(data[[1L]]) != n) {
    data <- lapply(data, rep_len, n)
  }
  data
}

ztp_negate_duration_data <- function(data) {
  lapply(data, function(f) {
    out <- -f
    out[!is.na(out) & out == 0] <- 0
    out
  })
}

# The common length of a duration and its relative_to (an option in
# Temporal, a vector recycled by R's rules here).
ztp_relative_length <- function(x, relative_to) {
  if (is.null(relative_to)) length(x) else ztp_common_length(x, relative_to)
}

# GetTemporalRelativeToOption: relative_to as a list of the four arguments
# the duration glue takes, recycled to n: plain epoch days (or NULL), and
# the instants, codes and zone table of a zoned value (or NULLs). A string
# that reads as a zoned date-time (it has a time zone annotation) is
# zoned, any other reads as a date-time (ToRelativeTemporalObject).
ztp_relative_to <- function(relative_to, n) {
  none <- list(days = NULL, zoned = NULL, codes = NULL, zones = NULL)
  if (is.null(relative_to)) {
    return(none)
  }
  if (n > 0L && !length(relative_to) %in% c(1L, n)) {
    stop_zutempo(
      sprintf(
        "`relative_to` has length %d, which cannot be recycled to %d",
        length(relative_to),
        n
      ),
      kind = "type"
    )
  }
  if (ztp_is_bare_na(relative_to)) {
    relative_to <- plain_date(relative_to)
  }
  if (is.character(relative_to)) {
    check <- .Call(
      C_ztp_r_parse_check,
      relative_to,
      ztp_parse_goals[["zoned_date_time"]]
    )
    absent <- is.na(relative_to)
    zoned <- !absent & is.na(check[["message"]])
    zoned[absent] <- any(!absent) && all(zoned[!absent])
    if (all(zoned) && length(zoned)) {
      relative_to <- zoned_date_time(relative_to)
    } else if (any(zoned)) {
      stop_zutempo(
        "`relative_to` strings must all carry a time zone in brackets, or none",
        kind = "type"
      )
    } else {
      # A date, not a date-time: "-271821-04-19" is a PlainDate, though
      # its midnight is before the first PlainDateTime.
      relative_to <- plain_date(relative_to)
    }
  }
  if (inherits(relative_to, "zutempo_zoned_date_time")) {
    idx <- rep_len(seq_along(relative_to), n)
    if (length(relative_to) == 0L && n > 0L) {
      idx <- rep_len(NA_integer_, n)
    }
    return(list(
      days = NULL,
      zoned = ztp_zdt_instant(relative_to)[idx],
      codes = ztp_zdt_codes(relative_to)[idx],
      zones = ztp_zdt_zones_ready(relative_to)
    ))
  }
  if (inherits(relative_to, "zutempo_plain_date_time")) {
    relative_to <- temporal_to_plain_date(relative_to)
  }
  if (!inherits(relative_to, "zutempo_plain_date")) {
    stop_zutempo(
      paste(
        "`relative_to` must be a plain_date(), a plain_date_time(),",
        "a zoned_date_time() or a string"
      ),
      kind = "type"
    )
  }
  none[["days"]] <- rep_len(unclass(relative_to), n)
  none
}

#' @rdname duration
#' @export
duration_compare <- function(x, y, relative_to = NULL) {
  x <- ztp_as_duration(x)
  y <- ztp_as_duration(y)
  n <- ztp_relative_length(seq_len(ztp_common_length(x, y)), relative_to)
  rel <- ztp_relative_to(relative_to, n)
  .Call(
    C_ztp_r_duration_compare,
    ztp_duration_data(x, n),
    ztp_duration_data(y, n),
    rel[["days"]],
    rel[["zoned"]],
    rel[["codes"]],
    rel[["zones"]]
  )
}

# --- fields -------------------------------------------------------------------

ztp_duration_field <- function(x, field) {
  unclass(x)[[field]]
}

#' @rdname temporal_fields
#' @export
years <- function(x, ...) UseMethod("years")
#' @rdname temporal_fields
#' @export
years.default <- function(x, ...) ztp_masked("years", x, ...)
#' @rdname temporal_fields
#' @export
years.zutempo_duration <- function(x, ...) ztp_duration_field(x, "years")

#' @rdname temporal_fields
#' @export
months <- function(x, ...) UseMethod("months")
#' @rdname temporal_fields
#' @export
months.default <- function(x, ...) ztp_masked("months", x, ...)
#' @rdname temporal_fields
#' @export
months.zutempo_duration <- function(x, ...) ztp_duration_field(x, "months")

#' @rdname temporal_fields
#' @export
weeks <- function(x, ...) UseMethod("weeks")
#' @rdname temporal_fields
#' @export
weeks.default <- function(x, ...) ztp_masked("weeks", x, ...)
#' @rdname temporal_fields
#' @export
weeks.zutempo_duration <- function(x, ...) ztp_duration_field(x, "weeks")

#' @rdname temporal_fields
#' @export
days <- function(x, ...) UseMethod("days")
#' @rdname temporal_fields
#' @export
days.default <- function(x, ...) ztp_masked("days", x, ...)
#' @rdname temporal_fields
#' @export
days.zutempo_duration <- function(x, ...) ztp_duration_field(x, "days")

#' @rdname temporal_fields
#' @export
hours <- function(x, ...) UseMethod("hours")
#' @rdname temporal_fields
#' @export
hours.default <- function(x, ...) ztp_masked("hours", x, ...)
#' @rdname temporal_fields
#' @export
hours.zutempo_duration <- function(x, ...) ztp_duration_field(x, "hours")

#' @rdname temporal_fields
#' @export
minutes <- function(x, ...) UseMethod("minutes")
#' @rdname temporal_fields
#' @export
minutes.default <- function(x, ...) ztp_masked("minutes", x, ...)
#' @rdname temporal_fields
#' @export
minutes.zutempo_duration <- function(x, ...) ztp_duration_field(x, "minutes")

#' @rdname temporal_fields
#' @export
seconds <- function(x, ...) UseMethod("seconds")
#' @rdname temporal_fields
#' @export
seconds.default <- function(x, ...) ztp_masked("seconds", x, ...)
#' @rdname temporal_fields
#' @export
seconds.zutempo_duration <- function(x, ...) ztp_duration_field(x, "seconds")

#' @rdname temporal_fields
#' @export
milliseconds <- function(x, ...) UseMethod("milliseconds")
#' @rdname temporal_fields
#' @export
milliseconds.default <- function(x, ...) ztp_masked("milliseconds", x, ...)
#' @rdname temporal_fields
#' @export
milliseconds.zutempo_duration <- function(x, ...) {
  ztp_duration_field(x, "milliseconds")
}

#' @rdname temporal_fields
#' @export
microseconds <- function(x, ...) UseMethod("microseconds")
#' @rdname temporal_fields
#' @export
microseconds.default <- function(x, ...) ztp_masked("microseconds", x, ...)
#' @rdname temporal_fields
#' @export
microseconds.zutempo_duration <- function(x, ...) {
  ztp_duration_field(x, "microseconds")
}

#' @rdname temporal_fields
#' @export
nanoseconds <- function(x, ...) UseMethod("nanoseconds")
#' @rdname temporal_fields
#' @export
nanoseconds.default <- function(x, ...) ztp_masked("nanoseconds", x, ...)
#' @rdname temporal_fields
#' @export
nanoseconds.zutempo_duration <- function(x, ...) {
  ztp_duration_field(x, "nanoseconds")
}

#' @rdname temporal_fields
#' @export
blank <- function(x, ...) UseMethod("blank")
#' @rdname temporal_fields
#' @export
blank.default <- function(x, ...) ztp_masked("blank", x, ...)
#' @rdname temporal_fields
#' @export
blank.zutempo_duration <- function(x, ...) ztp_duration_sign(x) == 0L

# DurationSign over the fields: the first non-zero field decides. The
# loop runs from the smallest field up, so the last write, the one that
# wins, is the largest non-zero field.
ztp_duration_sign <- function(x) {
  data <- unclass(x)
  out <- rep(0L, length(data[[1L]]))
  for (f in rev(ztp_duration_fields)) {
    nz <- !is.na(data[[f]]) & data[[f]] != 0
    out[nz] <- sign(data[[f]][nz])
  }
  out[is.na(data[[1L]])] <- NA_integer_
  as.integer(out)
}

#' @rdname temporal_fields
#' @export
Math.zutempo_duration <- function(x, ...) {
  switch(
    .Generic,
    sign = ztp_duration_sign(x),
    abs = temporal_abs(x),
    stop_zutempo(
      sprintf("%s() is not defined for a duration", .Generic),
      kind = "type"
    )
  )
}

# --- methods ------------------------------------------------------------------

#' @rdname temporal_with
#' @export
temporal_with.zutempo_duration <- function(x, ..., overflow = "constrain") {
  fields <- ztp_partial_fields(list(...), ztp_duration_fields)
  # Validated only: a duration has no field to constrain, and Temporal's
  # Duration with() takes no options. The argument is here for the generic.
  ztp_overflow_code(overflow)
  data <- unclass(x)
  for (f in names(fields)) {
    data[[f]] <- ztp_as_field(fields[[f]], f)
  }
  new_duration(.Call(C_ztp_r_duration_create, ztp_recycle(data)))
}

#' Negate or take the magnitude of a duration
#'
#' Temporal's `negated()` and `abs()`. `abs(x)` and `sign(x)` also work on
#' a `duration()` through R's `Math` group generic.
#'
#' @param x A `duration()`.
#' @return A `duration()`.
#' @examples
#' temporal_negated(duration("P1DT2H"))
#' temporal_abs(duration("-P1DT2H"))
#' sign(duration("-P1DT2H"))
#' @export
temporal_negated <- function(x) {
  UseMethod("temporal_negated")
}

#' @rdname temporal_negated
#' @export
temporal_negated.zutempo_duration <- function(x) {
  new_duration(ztp_negate_duration_data(unclass(x)))
}

#' @rdname temporal_negated
#' @export
temporal_abs <- function(x) {
  UseMethod("temporal_abs")
}

#' @rdname temporal_negated
#' @export
temporal_abs.zutempo_duration <- function(x) {
  new_duration(lapply(unclass(x), abs))
}

#' @rdname temporal_add
#' @export
temporal_add.zutempo_duration <- function(x, other, ...) {
  ztp_check_dots_empty(...)
  other <- ztp_as_duration(other)
  n <- ztp_common_length(x, other)
  new_duration(.Call(
    C_ztp_r_duration_add,
    ztp_duration_data(x, n),
    ztp_duration_data(other, n)
  ))
}

#' @rdname temporal_add
#' @export
temporal_subtract.zutempo_duration <- function(x, other, ...) {
  ztp_check_dots_empty(...)
  other <- ztp_as_duration(other)
  n <- ztp_common_length(x, other)
  new_duration(.Call(
    C_ztp_r_duration_add,
    ztp_duration_data(x, n),
    ztp_negate_duration_data(ztp_duration_data(other, n))
  ))
}

#' @rdname temporal_round
#' @export
temporal_round.zutempo_duration <- function(
  x,
  smallest_unit = NULL,
  rounding_increment = 1,
  rounding_mode = "halfExpand",
  ...,
  largest_unit = NULL,
  relative_to = NULL
) {
  ztp_check_dots_empty(...)
  smallest_given <- !is.null(smallest_unit)
  largest_given <- !is.null(largest_unit)
  if (!smallest_given && !largest_given) {
    stop_zutempo(
      "one of `smallest_unit` and `largest_unit` is required",
      kind = "range"
    )
  }
  smallest <- if (smallest_given) {
    ztp_unit_code(smallest_unit, "datetime")
  } else {
    ztp_unit_nanosecond
  }
  largest <- if (largest_given && !identical(largest_unit, "auto")) {
    ztp_unit_code(largest_unit, "datetime", name = "largest_unit")
  } else {
    ztp_unit_auto
  }
  mode <- ztp_rounding_mode_code(rounding_mode)
  increment <- ztp_unit_increment(rounding_increment, smallest)
  if (largest != ztp_unit_auto && largest > smallest) {
    stop_zutempo(
      "`largest_unit` must not be smaller than `smallest_unit`",
      kind = "range",
      option = "largest_unit"
    )
  }
  n <- ztp_relative_length(x, relative_to)
  rel <- ztp_relative_to(relative_to, n)
  new_duration(.Call(
    C_ztp_r_duration_round,
    ztp_duration_data(x, n),
    largest,
    smallest,
    increment,
    mode,
    smallest_given,
    rel[["days"]],
    rel[["zoned"]],
    rel[["codes"]],
    rel[["zones"]]
  ))
}

#' Total a duration in one unit
#'
#' Temporal's `total()`: the whole duration as a possibly fractional count
#' of `unit`. Years, months and weeks need `relative_to`; without it a day
#' counts 24 hours.
#'
#' @param x A `duration()`.
#' @param unit A Temporal unit, singular or plural.
#' @param relative_to A `plain_date()`, `plain_date_time()`,
#'   `zoned_date_time()` or a string one of them reads (a zone in brackets
#'   makes it zoned); with a zoned value, days follow the zone.
#' @return A double vector.
#' @examples
#' temporal_total(duration(hours = 25), "day")
#' temporal_total(duration(months = 1), "day", relative_to = "2026-02-01")
#' @export
temporal_total <- function(x, unit, relative_to = NULL) {
  UseMethod("temporal_total")
}

#' @rdname temporal_total
#' @export
temporal_total.zutempo_duration <- function(x, unit, relative_to = NULL) {
  if (missing(unit)) {
    ztp_option_required("unit")
  }
  code <- ztp_unit_code(unit, "datetime", name = "unit")
  n <- ztp_relative_length(x, relative_to)
  rel <- ztp_relative_to(relative_to, n)
  .Call(
    C_ztp_r_duration_total,
    ztp_duration_data(x, n),
    code,
    rel[["days"]],
    rel[["zoned"]],
    rel[["codes"]],
    rel[["zones"]]
  )
}

#' @rdname temporal_to_string
#' @export
temporal_to_string.zutempo_duration <- function(
  x,
  ...,
  fractional_second_digits = "auto",
  smallest_unit = NULL,
  rounding_mode = "trunc"
) {
  ztp_check_dots_empty(...)
  p <- ztp_precision_record(
    fractional_second_digits,
    smallest_unit,
    rounding_mode,
    minute = FALSE
  )
  .Call(
    C_ztp_r_duration_format,
    unclass(x),
    p[["precision"]],
    p[["increment"]],
    p[["unit"]],
    p[["mode"]]
  )
}

# --- plumbing for the record class --------------------------------------------

# A duration of length n with every element NA, which is what a logical
# NA becomes in `[<-` and c().
ztp_na_duration <- function(n) {
  new_duration(lapply(ztp_empty_duration_fields(), function(f) {
    rep(NA_real_, n)
  }))
}

ztp_duration_subset <- function(x, i) {
  new_duration(lapply(unclass(x), `[`, i))
}

#' @export
length.zutempo_duration <- function(x) length(unclass(x)[[1L]])
# The list's names are the fields, not element names: base R and vctrs
# read names() as the latter.
#' @export
names.zutempo_duration <- function(x) NULL
#' @export
`names<-.zutempo_duration` <- function(x, value) {
  if (!is.null(value)) {
    stop_zutempo("durations cannot have element names", kind = "type")
  }
  x
}
#' @export
`[.zutempo_duration` <- function(x, i, ...) ztp_duration_subset(x, i)
#' @export
`[[.zutempo_duration` <- function(x, i, ...) ztp_duration_subset(x, i)
#' @export
`[<-.zutempo_duration` <- function(x, i, value) {
  if (is.logical(value) && all(is.na(value))) {
    value <- ztp_na_duration(length(value))
  }
  ztp_check_same_class(x, value, "the replacement value")
  data <- unclass(x)
  v <- unclass(value)
  for (f in ztp_duration_fields) {
    data[[f]][i] <- v[[f]]
  }
  new_duration(data)
}
#' @export
`[[<-.zutempo_duration` <- function(x, i, value) `[<-`(x, i, value)
# The fields are not settable one by one, so `$<-` is always a type
# error. Passing it on to `[[<-` would read the name as an element index,
# and `d$hours <- duration(hours = 5)` would append an element.
#' @export
`$<-.zutempo_duration` <- function(x, name, value) {
  stop_zutempo(
    "the fields of a duration() cannot be set one by one; use temporal_with()",
    kind = "type"
  )
}
#' @export
c.zutempo_duration <- function(...) {
  dots <- list(...)
  dots <- dots[!vapply(dots, is.null, logical(1L))]
  dots <- lapply(dots, function(d) {
    if (is.logical(d) && all(is.na(d))) {
      return(ztp_na_duration(length(d)))
    }
    ztp_check_same_class(..1, d, "every argument of c()")
    d
  })
  data <- lapply(ztp_duration_fields, function(f) {
    do.call(c, lapply(dots, function(d) unclass(d)[[f]]))
  })
  names(data) <- ztp_duration_fields
  new_duration(data)
}
#' @export
rep.zutempo_duration <- function(x, ...) {
  new_duration(lapply(unclass(x), rep, ...))
}
# The ten fields, exactly: the key of `==`, which compares field by field
# (PT1S with 500 milliseconds is not PT1S with 500000 microseconds).
ztp_duration_key <- function(x, ...) {
  data <- unclass(x)
  key <- do.call(paste, lapply(data, function(f) sprintf("%a", f)))
  key[is.na(data[[1L]])] <- NA_character_
  key
}
#' @export
unique.zutempo_duration <- function(x, ...) x[!duplicated(x)]
#' @export
duplicated.zutempo_duration <- function(x, incomparables = FALSE, ...) {
  duplicated(ztp_duration_key(x), incomparables = incomparables, ...)
}
#' @export
anyDuplicated.zutempo_duration <- function(x, incomparables = FALSE, ...) {
  anyDuplicated(ztp_duration_key(x), incomparables = incomparables, ...)
}
#' @export
is.na.zutempo_duration <- function(x) is.na(unclass(x)[[1L]])
#' @export
anyNA.zutempo_duration <- function(x, recursive = FALSE) anyNA(unclass(x)[[1L]])
#' @export
`length<-.zutempo_duration` <- function(x, value) {
  new_duration(lapply(unclass(x), `length<-`, value))
}
# as.data.frame.vector() drops the names of a list, which are the fields
# here, so the one-column frame is built directly.
#' @export
as.data.frame.zutempo_duration <- function(
  x,
  row.names = NULL,
  optional = FALSE,
  ...,
  nm = deparse1(substitute(x))
) {
  force(nm)
  value <- list(x)
  if (!optional) {
    names(value) <- nm
  }
  structure(value, row.names = .set_row_names(length(x)), class = "data.frame")
}
#' @export
format.zutempo_duration <- function(x, ...) ztp_format(x, ...)
#' @export
as.character.zutempo_duration <- function(x, ...) temporal_to_string(x)
#' @export
print.zutempo_duration <- function(x, ...) ztp_print(x, ...)
#' @export
as.list.zutempo_duration <- function(x, ...) {
  lapply(seq_along(x), function(i) x[i])
}

# Durations free of calendar units order by their total nanoseconds; others
# cannot be ordered (design 6.5).
ztp_duration_order_key <- function(x) {
  data <- unclass(x)
  calendar <- !is.na(data[["years"]]) &
    (data[["years"]] != 0 | data[["months"]] != 0 | data[["weeks"]] != 0)
  if (any(calendar)) {
    stop_zutempo(
      paste(
        "durations with years, months or weeks cannot be ordered without",
        "`relative_to`; use duration_compare()"
      ),
      kind = "range",
      index = which(calendar)[1L]
    )
  }
  key <- .Call(C_ztp_r_duration_order_key, data)
  names(key) <- c("seconds", "nanoseconds")
  key
}

# The key as one integer rank per element, equal for equal durations and
# NA for NA, for xtfrm() and the comparison operators: the seconds and the
# nanoseconds are each exact, but no single double holds both past 2^53 ns.
ztp_duration_rank <- function(key) {
  n <- length(key[["seconds"]])
  out <- rep(NA_integer_, n)
  ok <- which(!is.na(key[["seconds"]]))
  if (length(ok) == 0L) {
    return(out)
  }
  s <- key[["seconds"]][ok]
  ns <- key[["nanoseconds"]][ok]
  o <- order(s, ns)
  new <- c(TRUE, diff(s[o]) != 0 | diff(ns[o]) != 0)
  out[ok[o]] <- cumsum(new)
  out
}

#' @export
xtfrm.zutempo_duration <- function(x) {
  ztp_duration_rank(ztp_duration_order_key(x))
}

#' @export
Ops.zutempo_duration <- function(e1, e2) {
  if (.Generic %in% c("==", "!=")) {
    a <- ztp_as_duration(e1)
    b <- ztp_as_duration(e2)
    n <- ztp_common_length(a, b)
    da <- ztp_duration_data(a, n)
    db <- ztp_duration_data(b, n)
    same <- rep(TRUE, n)
    for (f in ztp_duration_fields) {
      same <- same & da[[f]] == db[[f]]
    }
    return(if (.Generic == "==") same else !same)
  }
  if (.Generic %in% c("<", ">", "<=", ">=")) {
    a <- ztp_as_duration(e1)
    b <- ztp_as_duration(e2)
    n <- ztp_common_length(a, b)
    ka <- ztp_duration_order_key(a)
    kb <- ztp_duration_order_key(b)
    # Lexicographic on (seconds, nanoseconds): -1, 0 or 1 per element.
    sa <- rep_len(ka[["seconds"]], n)
    sb <- rep_len(kb[["seconds"]], n)
    cmp <- sign(sa - sb)
    tie <- !is.na(cmp) & cmp == 0
    cmp[tie] <- sign(
      rep_len(ka[["nanoseconds"]], n)[tie] -
        rep_len(kb[["nanoseconds"]], n)[tie]
    )
    return(get(.Generic)(cmp, 0))
  }
  stop_zutempo(
    sprintf(
      "`%s` is not defined for durations; use temporal_add() and friends",
      .Generic
    ),
    kind = "type"
  )
}
