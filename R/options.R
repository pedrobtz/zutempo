# Option normalisation (design 6.9: option bags become named arguments;
# design 10: an invalid option value is a zutempo_type_error). Each helper
# returns the integer code the C glue understands.

ztp_match_option <- function(value, choices, name) {
  if (!is.character(value) || length(value) != 1L || is.na(value)) {
    stop_zutempo(
      sprintf("`%s` must be a single string", name),
      kind = "type",
      option = name
    )
  }
  i <- match(value, choices)
  if (is.na(i)) {
    stop_zutempo(
      sprintf(
        "`%s` must be one of %s, not \"%s\"",
        name,
        paste0("\"", choices, "\"", collapse = ", "),
        value
      ),
      kind = "type",
      option = name
    )
  }
  i
}

# A required option that was not given: a type error, as GetOption throws
# a RangeError for an undefined required value (design 10).
ztp_option_required <- function(name) {
  stop_zutempo(sprintf("`%s` is required", name), kind = "type", option = name)
}

# GetTemporalOverflowOption, in the engine's order: 0 constrain, 1 reject.
ztp_overflows <- c("constrain", "reject")
ztp_overflow_constrain <- match("constrain", ztp_overflows) - 1L

ztp_overflow_code <- function(overflow) {
  ztp_match_option(overflow, ztp_overflows, "overflow") - 1L
}

# GetTemporalDisambiguationOption and GetTemporalOffsetOption, and the
# behaviour of InterpretISODateTimeOffset, in the order of the
# enumerations of src/ztp_zoned.h.
ztp_disambiguations <- c("compatible", "earlier", "later", "reject")
ztp_disambiguation_compatible <- match("compatible", ztp_disambiguations) - 1L

ztp_offset_options <- c("prefer", "use", "ignore", "reject")
ztp_offset_reject <- match("reject", ztp_offset_options) - 1L

ztp_offset_behaviours <- c("option", "exact", "wall", "start_of_day")
ztp_offset_behaviour_option <- match("option", ztp_offset_behaviours) - 1L
ztp_offset_behaviour_wall <- match("wall", ztp_offset_behaviours) - 1L
ztp_offset_behaviour_start_of_day <- match(
  "start_of_day",
  ztp_offset_behaviours
) -
  1L

ztp_disambiguation_code <- function(disambiguation) {
  ztp_match_option(disambiguation, ztp_disambiguations, "disambiguation") -
    1L
}

ztp_offset_option_code <- function(offset) {
  ztp_match_option(offset, ztp_offset_options, "offset") - 1L
}

# GetRoundingModeOption: Table 28, in the engine's order.
ztp_rounding_modes <- c(
  "ceil",
  "floor",
  "expand",
  "trunc",
  "halfCeil",
  "halfFloor",
  "halfExpand",
  "halfTrunc",
  "halfEven"
)

ztp_rounding_mode_code <- function(rounding_mode) {
  ztp_match_option(rounding_mode, ztp_rounding_modes, "rounding_mode") - 1L
}

# The units table (Temporal 13.17), singular and plural, in the engine's
# order: year 0 to nanosecond 9.
ztp_units <- c(
  "year",
  "month",
  "week",
  "day",
  "hour",
  "minute",
  "second",
  "millisecond",
  "microsecond",
  "nanosecond"
)
ztp_unit_category <- c(rep("date", 4L), rep("time", 6L))
ztp_unit_second <- match("second", ztp_units) - 1L
ztp_unit_nanosecond <- match("nanosecond", ztp_units) - 1L
# A largest unit of "auto": the engine takes the largest non-zero unit.
ztp_unit_auto <- -1L

# GetTemporalUnitValuedOption and ValidateTemporalUnitValue. `group` is
# the unit group the member accepts; `extra` names units accepted on top.
ztp_unit_code <- function(
  unit,
  group,
  extra = character(),
  name = "smallest_unit"
) {
  if (!is.character(unit) || length(unit) != 1L || is.na(unit)) {
    stop_zutempo(
      sprintf("`%s` must be a single string", name),
      kind = "type",
      option = name
    )
  }
  i <- match(unit, ztp_units)
  if (is.na(i)) {
    i <- match(unit, paste0(ztp_units, "s"))
  }
  if (is.na(i)) {
    stop_zutempo(
      sprintf("`%s` must be a Temporal unit, not \"%s\"", name, unit),
      kind = "type",
      option = name
    )
  }
  allowed <- ztp_unit_category[i] == group ||
    group == "datetime" ||
    ztp_units[i] %in% extra
  if (!allowed) {
    stop_zutempo(
      sprintf("`%s` cannot be \"%s\" here", name, unit),
      kind = "range",
      option = name
    )
  }
  i - 1L
}

# GetRoundingIncrementOption followed by ValidateTemporalRoundingIncrement.
# `maximum` is the dividend the increment must divide; when `inclusive`
# is FALSE the increment must also be smaller than it.
ztp_increment <- function(rounding_increment, maximum, inclusive) {
  increment <- ztp_increment_value(rounding_increment)
  limit <- if (inclusive) maximum else maximum - 1
  if (increment > limit || maximum %% increment != 0) {
    stop_zutempo(
      sprintf(
        "`rounding_increment` %s does not divide %s evenly",
        format(increment, scientific = FALSE),
        format(maximum, scientific = FALSE)
      ),
      kind = "range",
      option = "rounding_increment"
    )
  }
  increment
}

# A numeric option as one double, NA when it is not a single number. An
# integer that no double equals is beyond every option's range, and so is Inf.
ztp_option_number <- function(x) {
  if (!ztp_is_field_like(x) || length(x) != 1L) {
    return(NA_real_)
  }
  tryCatch(ztp_as_field(x, "x"), zutempo_range_error = function(e) Inf)
}

# GetRoundingIncrementOption alone: a positive integer up to 10^9. A date
# unit has no maximum, so this is the whole check for its increment.
ztp_increment_value <- function(rounding_increment) {
  increment <- ztp_option_number(rounding_increment)
  if (is.na(increment)) {
    stop_zutempo(
      "`rounding_increment` must be a single number",
      kind = "type",
      option = "rounding_increment"
    )
  }
  increment <- trunc(increment)
  if (!is.finite(increment) || increment < 1 || increment > 1e9) {
    stop_zutempo(
      "`rounding_increment` must be between 1 and 1000000000",
      kind = "range",
      option = "rounding_increment"
    )
  }
  increment
}

# The increment for rounding to the unit with code `smallest`, as since(),
# until() and a duration's round() check it: below the unit's maximum,
# which a date unit does not have.
ztp_unit_increment <- function(rounding_increment, smallest) {
  maximum <- ztp_unit_maximum[ztp_units[smallest + 1L]]
  if (is.na(maximum)) {
    ztp_increment_value(rounding_increment)
  } else {
    ztp_increment(rounding_increment, maximum[[1L]], inclusive = FALSE)
  }
}

# "Maximum duration rounding increment" of the units table.
ztp_unit_maximum <- c(
  hour = 24,
  minute = 60,
  second = 60,
  millisecond = 1000,
  microsecond = 1000,
  nanosecond = 1000
)

# The rounding options of round(): smallest_unit is required.
ztp_round_options <- function(
  smallest_unit,
  rounding_increment,
  rounding_mode,
  allow_day = FALSE
) {
  unit <- ztp_unit_code(
    smallest_unit,
    "time",
    extra = if (allow_day) "day" else character()
  )
  mode <- ztp_rounding_mode_code(rounding_mode)
  if (ztp_units[unit + 1L] == "day") {
    increment <- ztp_increment(rounding_increment, 1, inclusive = TRUE)
  } else {
    increment <- ztp_increment(
      rounding_increment,
      ztp_unit_maximum[[ztp_units[unit + 1L]]],
      inclusive = FALSE
    )
  }
  list(unit = unit, increment = increment, mode = mode)
}

# Calendar identifiers: only "iso8601", matched ASCII case-insensitively
# (design D7). An ISO string names its calendar annotation, or "iso8601"
# (ParseTemporalCalendarString). Anything else is a range error, as
# CanonicalizeCalendar throws for an unknown calendar.
ztp_check_calendar <- function(calendar) {
  if (!is.character(calendar) || length(calendar) != 1L || is.na(calendar)) {
    stop_zutempo("`calendar` must be a single string", kind = "type")
  }
  calendar <- .Call(C_ztp_r_calendar_string, calendar)
  if (tolower(calendar) != "iso8601") {
    stop_zutempo(
      sprintf(
        "calendar \"%s\" is not supported; only \"iso8601\" is",
        calendar
      ),
      kind = "range"
    )
  }
  "iso8601"
}

# ParseMonthCode for the ISO calendar: "M01" to "M12", never a leap month.
ztp_month_from_code <- function(month_code) {
  if (!is.character(month_code)) {
    stop_zutempo("`month_code` must be a character vector", kind = "type")
  }
  ok <- is.na(month_code) | grepl("^M(0[1-9]|1[0-2])$", month_code)
  if (!all(ok)) {
    bad <- which(!ok)[1L]
    stop_zutempo(
      sprintf(
        "\"%s\" is not a month code of the ISO 8601 calendar",
        month_code[bad]
      ),
      kind = "range",
      index = bad
    )
  }
  as.double(substr(month_code, 2L, 3L))
}

# The precisions the formatter takes besides a digit count
# (ZTP_PRECISION_* in src/ztp_format.h).
ztp_precision_auto <- -1L
ztp_precision_minute <- -2L

# GetTemporalFractionalSecondDigitsOption: "auto" (ztp_precision_auto) or
# a number floored to 0 to 9. Another string is an invalid value (a type
# error, design 10); a number out of range or not finite is a range error.
ztp_fractional_digits <- function(fractional_second_digits) {
  x <- fractional_second_digits
  if (is.character(x) && length(x) == 1L && !is.na(x)) {
    if (identical(x, "auto")) {
      return(ztp_precision_auto)
    }
    stop_zutempo(
      sprintf(
        "`fractional_second_digits` must be \"auto\" or 0 to 9, not \"%s\"",
        x
      ),
      kind = "type",
      option = "fractional_second_digits"
    )
  }
  x <- ztp_option_number(x)
  if (is.na(x)) {
    stop_zutempo(
      "`fractional_second_digits` must be \"auto\" or a single number",
      kind = "type",
      option = "fractional_second_digits"
    )
  }
  digits <- floor(x)
  if (!is.finite(digits) || digits < 0 || digits > 9) {
    stop_zutempo(
      "`fractional_second_digits` must be between 0 and 9",
      kind = "range",
      option = "fractional_second_digits"
    )
  }
  as.integer(digits)
}

# ToSecondsStringPrecisionRecord after the options of toString(): the
# precision the formatter writes (ztp_precision_auto, ztp_precision_minute
# or a digit count) and the unit, increment and rounding mode the value is
# rounded with first. A smallest unit wins over the digits; "hour" is never
# allowed, "minute" only when `minute` is TRUE (not for a duration).
ztp_precision_record <- function(
  fractional_second_digits = "auto",
  smallest_unit = NULL,
  rounding_mode = "trunc",
  minute = TRUE
) {
  digits <- ztp_fractional_digits(fractional_second_digits)
  mode <- ztp_rounding_mode_code(rounding_mode)
  if (!is.null(smallest_unit)) {
    unit <- ztp_unit_code(smallest_unit, "time")
    name <- ztp_units[unit + 1L]
    if (name == "hour" || (!minute && name == "minute")) {
      stop_zutempo(
        sprintf("`smallest_unit` cannot be \"%s\" here", smallest_unit),
        kind = "range",
        option = "smallest_unit"
      )
    }
    precision <- c(
      minute = ztp_precision_minute,
      second = 0L,
      millisecond = 3L,
      microsecond = 6L,
      nanosecond = 9L
    )[[name]]
    return(list(precision = precision, unit = unit, increment = 1, mode = mode))
  }
  if (digits < 0L) {
    return(list(
      precision = ztp_precision_auto,
      unit = ztp_unit_nanosecond,
      increment = 1,
      mode = mode
    ))
  }
  if (digits == 0L) {
    return(list(
      precision = 0L,
      unit = ztp_unit_second,
      increment = 1,
      mode = mode
    ))
  }
  # One to three digits round to milliseconds, four to six to
  # microseconds, seven to nine to nanoseconds.
  list(
    precision = digits,
    unit = ztp_unit_second + (digits + 2L) %/% 3L,
    increment = 10^((3L - digits %% 3L) %% 3L),
    mode = mode
  )
}

# Whether a precision record asks for rounding before formatting: a unit
# coarser than the nanosecond, or an increment above one.
ztp_needs_rounding <- function(p) {
  p[["unit"]] != ztp_unit_nanosecond || p[["increment"]] != 1
}

# GetTemporalShowCalendarNameOption, GetTemporalShowTimeZoneNameOption and
# GetTemporalShowOffsetOption, as the codes of src/ztp_format.h and
# src/ztp_zoned.h.
ztp_show_calendar_code <- function(calendar_name) {
  choices <- c("auto", "always", "never", "critical")
  ztp_match_option(calendar_name, choices, "calendar_name") - 1L
}

ztp_show_time_zone_code <- function(time_zone_name) {
  choices <- c("auto", "never", "critical")
  ztp_match_option(time_zone_name, choices, "time_zone_name") - 1L
}

ztp_show_offset <- function(offset) {
  ztp_match_option(offset, c("auto", "never"), "offset") == 1L
}

# format() hands Temporal's formatting options to temporal_to_string() and
# drops the arguments base R's formatting machinery adds (justify, width
# and the like), so that print() and data frames keep working.
ztp_format <- function(x, ...) {
  dots <- list(...)
  method <- get(
    paste0("temporal_to_string.", class(x)[1L]),
    envir = asNamespace("zutempo"),
    mode = "function"
  )
  keep <- setdiff(names(formals(method)), c("x", "..."))
  dots <- dots[!is.null(names(dots)) & names(dots) %in% keep]
  do.call(temporal_to_string, c(list(x), dots))
}
