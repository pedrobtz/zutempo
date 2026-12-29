# zutempo (development version)

* `epoch_nanoseconds()` has a `type` argument. `type = "int128"` returns an
  `int128` vector of the zuint package, which sorts and computes as numbers.
  The default is still decimal strings, whether zuint is installed or not.
  An argument it does not know is now an error; it was ignored (#182).
* `instant_from_epoch_nanoseconds()` reads zuint's `int64`, `uint64`,
  `int128` and `uint128` exactly. It rounded them to a double or, with zuint
  not loaded, read an `int64` `NA` as 1970 (#182).

# zutempo 0.1.0

* Initial CRAN release.
* The Temporal types of ECMA-262 as R vectors, in the ISO 8601 calendar:
  `instant()`, `zoned_date_time()`, `plain_date_time()`, `plain_date()`,
  `plain_time()`, `plain_year_month()`, `plain_month_day()` and
  `duration()`, with every member of the pinned specification. Each type's
  help page has a table from the Temporal member to its R function.
* Arithmetic over the specification's full ranges with exact 128-bit
  intermediates: `temporal_add()`, `temporal_subtract()`,
  `temporal_since()`, `temporal_until()`, `temporal_round()`,
  `temporal_total()` and the `*_compare()` functions, with
  `relative_to` for calendar units. Results match those of the same
  operation in a browser or in Node.js.
* Named IANA time zones from the same database base R reads, fat or slim,
  with Temporal's `disambiguation` and `offset` rules for clock gaps and
  folds, `temporal_get_time_zone_transition()` and
  `zutempo_tz_reset()`. `zutempo_info()` reports the database in use.
* The `Temporal.Now` functions: `now_instant()`, `now_time_zone_id()`,
  `now_zoned_date_time_iso()` and the plain ones.
* Strings in the format of RFC 9557, with every annotation, in both
  directions: the constructors read them, and `temporal_to_string()` and
  `format()` take the options of each type's `toString()`.
  `zutempo_parse()` reads a character vector as any type, with `NA` for
  the strings it cannot read, and `zutempo_parse_errors()` lists them.
* Conversions to and from base R: `Date`, `POSIXct`, `POSIXlt` and
  `difftime`. The vectors subset, combine, sort, print and sit in data
  frames, with `vctrs` and `pillar` methods when those packages are
  installed.
* Errors are conditions of class `zutempo_error` and a subclass
  (`zutempo_range_error`, `zutempo_parse_error`, `zutempo_type_error`,
  `zutempo_tz_error`) carrying the index of the first failing element.
* Checked against `temporal-polyfill` and against test262's Temporal
  tests, and against base R's UTC offsets for every zone.
