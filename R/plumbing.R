# The vector plumbing shared by every zutempo class (design 4.1): values
# are plain R vectors with a class attribute, so the methods here keep
# that class through subsetting, combination and printing.

# The classes stored as a bare atomic vector with only a class attribute:
# the plain types and the instant. They share this file's methods and the
# vctrs registration.
ztp_atomic_classes <- c(
  "zutempo_plain_date",
  "zutempo_plain_time",
  "zutempo_plain_date_time",
  "zutempo_plain_year_month",
  "zutempo_plain_month_day",
  "zutempo_instant"
)

new_plain_date <- function(days = integer()) {
  structure(days, class = "zutempo_plain_date")
}

new_plain_time <- function(ns = double()) {
  structure(ns, class = "zutempo_plain_time")
}

new_plain_date_time <- function(z = complex()) {
  z[is.na(z)] <- NA_complex_
  structure(z, class = "zutempo_plain_date_time")
}

new_plain_year_month <- function(months = integer()) {
  structure(months, class = "zutempo_plain_year_month")
}

new_plain_month_day <- function(codes = integer()) {
  structure(codes, class = "zutempo_plain_month_day")
}

# A missing complex value is NA in both parts: R's coercion of a bare NA
# leaves the imaginary part 0, which would make two missing date-times
# differ.
ztp_restore <- function(data, template) {
  if (is.complex(data)) {
    data[is.na(data)] <- NA_complex_
  }
  class(data) <- oldClass(template)
  data
}

ztp_check_same_class <- function(x, value, what) {
  if (!identical(oldClass(value), oldClass(x))) {
    stop_zutempo(
      sprintf(
        "%s must be a %s, not a %s",
        what,
        oldClass(x)[1L],
        paste(class(value), collapse = "/")
      ),
      kind = "type"
    )
  }
}

# Recycling by R's rule restricted to length 1 or a common length; a
# zero-length argument gives a zero-length result.
ztp_recycle <- function(args) {
  lens <- lengths(args)
  n <- if (length(lens) && any(lens == 0L)) 0L else max(lens, 0L)
  bad <- lens != 1L & lens != n
  if (any(bad)) {
    stop_zutempo(
      sprintf(
        "arguments cannot be recycled to a common length (lengths %s)",
        paste(lens, collapse = ", ")
      ),
      kind = "type"
    )
  }
  lapply(args, function(a) if (length(a) == n) a else rep_len(a, n))
}

# The common length of two vectors under the same rule as ztp_recycle().
ztp_common_length <- function(x, y) {
  lx <- length(x)
  ly <- length(y)
  if (lx == 0L || ly == 0L) {
    return(0L)
  }
  if (lx != 1L && ly != 1L && lx != ly) {
    stop_zutempo(
      sprintf(
        "arguments cannot be recycled to a common length (lengths %d, %d)",
        lx,
        ly
      ),
      kind = "type"
    )
  }
  max(lx, ly)
}

# Lexicographic comparison of two complex values, real part first: the
# order of instants and of plain date-times. Recycled.
ztp_compare_complex <- function(x, y) {
  args <- ztp_recycle(list(unclass(x), unclass(y)))
  a <- args[[1L]]
  b <- args[[2L]]
  out <- as.integer(sign(Re(a) - Re(b)))
  tie <- !is.na(out) & out == 0L
  out[tie] <- as.integer(sign(Im(a)[tie] - Im(b)[tie]))
  out
}

ztp_check_dots_empty <- function(...) {
  if (...length() > 0L) {
    nms <- ...names()
    what <- if (is.null(nms)) {
      "unnamed arguments"
    } else {
      paste0("`", nms[nzchar(nms)], "`", collapse = ", ")
    }
    stop_zutempo(paste("unused arguments:", what), kind = "type")
  }
}

# R's bare NA: an unclassed logical vector of NAs. Where a Temporal value
# is accepted it stands for a missing one (design 6.8), as in c() and
# `[<-`.
ztp_is_bare_na <- function(x) {
  is.logical(x) && !is.object(x) && length(x) > 0L && all(is.na(x))
}

# Classes whose storage is the number they stand for: base R's, and the
# labels of Hmisc. A class that is or extends "numeric", "double" or
# "integer" says so itself, as haven's labels and tibble's num() do.
ztp_plain_number_classes <- c(
  "AsIs",
  "noquote",
  "roman",
  "octmode",
  "hexmode",
  "table",
  "xtabs",
  "summaryDefault",
  "ts",
  "labelled"
)
ztp_number_base_classes <- c("numeric", "double", "integer")
# Never a number, whatever else the class names.
ztp_not_number_classes <- c("factor", "Date", "POSIXt", "difftime")

# How a number is stored (design 6.11): "plain" when the storage is the
# number, "integer64" for the bits of 64-bit integers in doubles, "zuint" for
# the wider integers of zuint, and "none" for what is not a number, or is one
# of a class zutempo does not know. The class alone decides: is.numeric() and
# as.double() would ask the methods that happen to be loaded (#183).
ztp_number_storage <- function(x) {
  class <- oldClass(x)
  if (any(class %in% ztp_zuint_classes)) {
    return("zuint")
  }
  if ("integer64" %in% class) {
    return(if (is.double(x)) "integer64" else "none")
  }
  plain <- if (is.logical(x)) {
    # R's bare NA.
    all(is.na(x))
  } else {
    typeof(x) %in%
      c("integer", "double") &&
      !any(class %in% ztp_not_number_classes) &&
      (all(class %in% ztp_plain_number_classes) ||
        any(class %in% ztp_number_base_classes))
  }
  if (plain) "plain" else "none"
}

# A field argument: a number, or a logical vector of NAs.
ztp_is_field_like <- function(x) {
  ztp_number_storage(x) != "none"
}

# A field argument as doubles. An integer that no double equals is a
# zutempo_range_error, never rounded.
ztp_as_field <- function(x, name) {
  if (is.null(x)) {
    return(NULL)
  }
  switch(
    ztp_number_storage(x),
    plain = as.double(unclass(x)),
    integer64 = .Call(C_ztp_r_integer_to_double, x, name),
    zuint = .Call(C_ztp_r_integer_to_double, ztp_zuint_text(x), name),
    stop_zutempo(
      sprintf(
        "`%s` must be a plain number, not an object of class %s",
        name,
        class(x)[1L]
      ),
      kind = "type"
    )
  )
}

# IsPartialTemporalObject and PrepareCalendarFields with ~partial~: the
# replacement fields must be named, known and at least one.
ztp_partial_fields <- function(fields, allowed) {
  nms <- names(fields)
  if (length(fields) == 0L) {
    stop_zutempo("at least one field to replace is required", kind = "type")
  }
  # A NULL field is neither a value nor an absent field; each type read
  # it differently (#169).
  null <- vapply(fields, is.null, logical(1L))
  if (any(null)) {
    stop_zutempo(
      sprintf("`%s` must not be NULL", names(fields)[which(null)[1L]]),
      kind = "type"
    )
  }
  if (is.null(nms) || any(!nzchar(nms))) {
    stop_zutempo("fields to replace must be named", kind = "type")
  }
  unknown <- setdiff(nms, allowed)
  if (length(unknown)) {
    stop_zutempo(
      sprintf(
        "unknown field%s %s",
        if (length(unknown) > 1L) "s" else "",
        paste0("`", unknown, "`", collapse = ", ")
      ),
      kind = "type"
    )
  }
  if (anyDuplicated(nms)) {
    stop_zutempo("each field may be given once", kind = "type")
  }
  fields
}

# CalendarMergeFields then CalendarResolveFields for the ISO calendar.
ztp_merge_date_fields <- function(current, fields) {
  year <- if (!is.null(fields[["year"]])) {
    ztp_as_field(fields[["year"]], "year")
  } else {
    current[["year"]]
  }
  day <- if (!is.null(fields[["day"]])) {
    ztp_as_field(fields[["day"]], "day")
  } else {
    current[["day"]]
  }
  if (is.null(fields[["month"]]) && is.null(fields[["month_code"]])) {
    return(ztp_recycle(list(
      year = year,
      month = current[["month"]],
      day = day
    )))
  }
  ztp_date_fields(
    year,
    ztp_as_field(fields[["month"]], "month"),
    day,
    fields[["month_code"]]
  )
}

# --- subsetting and combination -----------------------------------------------

ztp_subset <- function(x, i) {
  ztp_restore(unclass(x)[i], x)
}

ztp_subset2 <- function(x, i) {
  ztp_restore(unclass(x)[[i]], x)
}

ztp_assign <- function(x, i, value) {
  if (is.null(value)) {
    stop_zutempo("cannot assign NULL", kind = "type")
  }
  # A changed vector is no longer the value zutempo_parse() returned (#169).
  attr(x, "parse_errors") <- NULL
  data <- unclass(x)
  # A bare missing value of any atomic type (NA, NA_real_, NA_character_,
  # ...) is a missing element. It is written as the class's own NA: copying
  # its type would turn the whole vector into doubles or strings (#154).
  if (
    is.atomic(value) &&
      !is.object(value) &&
      length(value) > 0L &&
      all(is.na(value))
  ) {
    data[i] <- NA
    return(ztp_restore(data, x))
  }
  ztp_check_same_class(x, value, "the replacement value")
  data[i] <- unclass(value)
  ztp_restore(data, x)
}

# NULL arguments drop out and a bare NA (a logical of NAs) joins as a
# missing value, as c() on a Date allows; anything else must share the
# class.
ztp_combine <- function(x, dots) {
  dots <- dots[!vapply(dots, is.null, logical(1L))]
  for (d in dots) {
    if (is.logical(d) && all(is.na(d))) {
      next
    }
    ztp_check_same_class(x, d, "every argument of c()")
  }
  ztp_restore(do.call(c, lapply(dots, unclass)), x)
}

#' @export
`[.zutempo_plain_date` <- function(x, i, ...) ztp_subset(x, i)
#' @export
`[.zutempo_plain_time` <- function(x, i, ...) ztp_subset(x, i)
#' @export
`[.zutempo_plain_date_time` <- function(x, i, ...) ztp_subset(x, i)

#' @export
`[[.zutempo_plain_date` <- function(x, i, ...) ztp_subset2(x, i)
#' @export
`[[.zutempo_plain_time` <- function(x, i, ...) ztp_subset2(x, i)
#' @export
`[[.zutempo_plain_date_time` <- function(x, i, ...) ztp_subset2(x, i)

#' @export
`[<-.zutempo_plain_date` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
`[<-.zutempo_plain_time` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
`[<-.zutempo_plain_date_time` <- function(x, i, value) ztp_assign(x, i, value)

#' @export
`[[<-.zutempo_plain_date` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
`[[<-.zutempo_plain_time` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
`[[<-.zutempo_plain_date_time` <- function(x, i, value) ztp_assign(x, i, value)

#' @export
c.zutempo_plain_date <- function(...) ztp_combine(..1, list(...))
#' @export
c.zutempo_plain_time <- function(...) ztp_combine(..1, list(...))
#' @export
c.zutempo_plain_date_time <- function(...) ztp_combine(..1, list(...))

#' @export
rep.zutempo_plain_date <- function(x, ...) ztp_restore(rep(unclass(x), ...), x)
#' @export
rep.zutempo_plain_time <- function(x, ...) ztp_restore(rep(unclass(x), ...), x)
#' @export
rep.zutempo_plain_date_time <- function(x, ...) {
  ztp_restore(rep(unclass(x), ...), x)
}

#' @export
unique.zutempo_plain_date <- function(x, ...) {
  ztp_restore(unique(unclass(x), ...), x)
}
#' @export
unique.zutempo_plain_time <- function(x, ...) {
  ztp_restore(unique(unclass(x), ...), x)
}
#' @export
unique.zutempo_plain_date_time <- function(x, ...) {
  ztp_restore(unique(unclass(x), ...), x)
}

#' @export
`length<-.zutempo_plain_date` <- function(x, value) {
  ztp_restore(`length<-`(unclass(x), value), x)
}
#' @export
`length<-.zutempo_plain_time` <- function(x, value) {
  ztp_restore(`length<-`(unclass(x), value), x)
}
#' @export
`length<-.zutempo_plain_date_time` <- function(x, value) {
  ztp_restore(`length<-`(unclass(x), value), x)
}

#' @export
as.data.frame.zutempo_plain_date <- function(x, ...) {
  as.data.frame.vector(x, ...)
}
#' @export
as.data.frame.zutempo_plain_time <- function(x, ...) {
  as.data.frame.vector(x, ...)
}
#' @export
as.data.frame.zutempo_plain_date_time <- function(x, ...) {
  as.data.frame.vector(x, ...)
}

# --- ordering -----------------------------------------------------------------

# Chronological order: epoch days and nanoseconds of day sort as numbers.

#' @export
xtfrm.zutempo_plain_date <- function(x) as.vector(unclass(x))
#' @export
xtfrm.zutempo_plain_time <- function(x) as.vector(unclass(x))
# Chronological order of a complex value: by its real part then its
# imaginary part, exactly, through order() rather than a lossy double.
ztp_order_key_complex <- function(x) {
  z <- unclass(x)
  o <- order(Re(z), Im(z), na.last = NA)
  out <- rep(NA_real_, length(z))
  if (length(o)) {
    s <- z[o]
    n <- length(s)
    starts <- c(TRUE, Re(s)[-1L] != Re(s)[-n] | Im(s)[-1L] != Im(s)[-n])
    out[o] <- cumsum(starts)
  }
  out
}

#' @export
xtfrm.zutempo_plain_date_time <- function(x) ztp_order_key_complex(x)

# --- text ---------------------------------------------------------------------

#' @export
format.zutempo_plain_date <- function(x, ...) ztp_format(x, ...)
#' @export
format.zutempo_plain_time <- function(x, ...) ztp_format(x, ...)
#' @export
format.zutempo_plain_date_time <- function(x, ...) ztp_format(x, ...)

#' @export
as.character.zutempo_plain_date <- function(x, ...) temporal_to_string(x)
#' @export
as.character.zutempo_plain_time <- function(x, ...) temporal_to_string(x)
#' @export
as.character.zutempo_plain_date_time <- function(x, ...) temporal_to_string(x)

ztp_print <- function(x, ...) {
  cat(sprintf("<%s[%d]>\n", oldClass(x)[1L], length(x)))
  if (length(x)) {
    print(format(x), quote = FALSE, ...)
  }
  invisible(x)
}

#' @export
print.zutempo_plain_date <- function(x, ...) ztp_print(x, ...)
#' @export
print.zutempo_plain_time <- function(x, ...) ztp_print(x, ...)
#' @export
print.zutempo_plain_date_time <- function(x, ...) ztp_print(x, ...)

# --- the partial-date classes -------------------------------------------------

#' @export
`[.zutempo_plain_year_month` <- function(x, i, ...) ztp_subset(x, i)
#' @export
`[[.zutempo_plain_year_month` <- function(x, i, ...) ztp_subset2(x, i)
#' @export
`[<-.zutempo_plain_year_month` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
`[[<-.zutempo_plain_year_month` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
c.zutempo_plain_year_month <- function(...) ztp_combine(..1, list(...))
#' @export
rep.zutempo_plain_year_month <- function(x, ...) {
  ztp_restore(rep(unclass(x), ...), x)
}
#' @export
unique.zutempo_plain_year_month <- function(x, ...) {
  ztp_restore(unique(unclass(x), ...), x)
}
#' @export
`length<-.zutempo_plain_year_month` <- function(x, value) {
  ztp_restore(`length<-`(unclass(x), value), x)
}
#' @export
as.data.frame.zutempo_plain_year_month <- function(x, ...) {
  as.data.frame.vector(x, ...)
}
#' @export
xtfrm.zutempo_plain_year_month <- function(x) as.vector(unclass(x))
#' @export
format.zutempo_plain_year_month <- function(x, ...) ztp_format(x, ...)
#' @export
as.character.zutempo_plain_year_month <- function(x, ...) temporal_to_string(x)
#' @export
print.zutempo_plain_year_month <- function(x, ...) ztp_print(x, ...)

#' @export
`[.zutempo_plain_month_day` <- function(x, i, ...) ztp_subset(x, i)
#' @export
`[[.zutempo_plain_month_day` <- function(x, i, ...) ztp_subset2(x, i)
#' @export
`[<-.zutempo_plain_month_day` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
`[[<-.zutempo_plain_month_day` <- function(x, i, value) ztp_assign(x, i, value)
#' @export
c.zutempo_plain_month_day <- function(...) ztp_combine(..1, list(...))
#' @export
rep.zutempo_plain_month_day <- function(x, ...) {
  ztp_restore(rep(unclass(x), ...), x)
}
#' @export
unique.zutempo_plain_month_day <- function(x, ...) {
  ztp_restore(unique(unclass(x), ...), x)
}
#' @export
`length<-.zutempo_plain_month_day` <- function(x, value) {
  ztp_restore(`length<-`(unclass(x), value), x)
}
#' @export
as.data.frame.zutempo_plain_month_day <- function(x, ...) {
  as.data.frame.vector(x, ...)
}
#' @export
xtfrm.zutempo_plain_month_day <- function(x) as.vector(unclass(x))
#' @export
format.zutempo_plain_month_day <- function(x, ...) ztp_format(x, ...)
#' @export
as.character.zutempo_plain_month_day <- function(x, ...) temporal_to_string(x)
#' @export
print.zutempo_plain_month_day <- function(x, ...) ztp_print(x, ...)
