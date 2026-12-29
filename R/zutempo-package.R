#' @section Scope:
#' zutempo implements every member of the eight Temporal types and
#' `Temporal.Now` in the pinned specification (`zutempo_info()`), in the
#' ISO 8601 calendar. It does not include:
#'
#' * calendars other than ISO 8601 (Hebrew, Japanese and the others come
#'   from ECMA-402, with CLDR data);
#' * locale formatting (`toLocaleString()`): convert to `POSIXct` and use
#'   base R's `format()`;
#' * custom time zones, or POSIX TZ strings as zone identifiers;
#' * arithmetic and comparison operators on dates and times (`x + d`,
#'   `x < y`, `x == y`): they raise a `zutempo_type_error`. Use the
#'   functions, such as [temporal_add()], [temporal_equals()] and
#'   [plain_date_compare()]. Durations do compare with `==` and `<`.
#'
#' `sort()`, `order()`, `min()`, `max()` and `range()` use each type's
#' `compare()` order; a zoned value sorts by its instant. A
#' `plain_month_day()` has no `compare()` in Temporal: it sorts by month and
#' day, but has no `min()`, `max()` or `range()`.
#' `rank()` compares with operators, so use `rank(xtfrm(x))`.
#'
#' @section Numbers:
#' An argument that takes a number takes R's integers and doubles, and 64-bit
#' integers: `integer64` of the bit64 package, and `int64`, `uint64`,
#' `int128` and `uint128` of the zuint package. An `integer64` or `int64` is
#' read from its storage, so the result is the same whether or not its
#' package is loaded.
#'
#' * [instant_from_epoch_nanoseconds()] reads every such integer exactly.
#' * Everywhere else the number becomes a double, as in Temporal. An integer
#'   beyond 2^53 that no double equals is a `zutempo_range_error`, never
#'   rounded.
#'
#' A number of a class zutempo does not know, such as one with units, is a
#' `zutempo_type_error`: convert it to a plain number first. Classes that
#' only label or print a number are read as the number: those of `I()`,
#' `table()`, `ts()` and the like, the labels of the haven and Hmisc
#' packages, and any class that extends `"numeric"`, `"double"` or
#' `"integer"`.
#'
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
#' @useDynLib zutempo, .registration = TRUE, .fixes = "C_"
## usethis namespace: end
NULL
