# Changelog

## zutempo (development version)

- [`epoch_nanoseconds()`](https://pedrobtz.github.io/zutempo/reference/temporal_fields.md)
  has a `type` argument. `type = "int128"` returns an `int128` vector of
  the zuint package, which sorts and computes as numbers. The default is
  still decimal strings, whether zuint is installed or not. An argument
  it does not know is now an error; it was ignored
  ([\#182](https://github.com/pedrobtz/zutempo/issues/182)).
- [`instant_from_epoch_nanoseconds()`](https://pedrobtz.github.io/zutempo/reference/instant.md)
  reads zuint’s `int64`, `uint64`, `int128` and `uint128` exactly. It
  rounded them to a double or, with zuint not loaded, read an `int64`
  `NA` as 1970
  ([\#182](https://github.com/pedrobtz/zutempo/issues/182)).
- 64-bit integers, bit64’s `integer64` and zuint’s `int64`, are read
  exactly in every argument that takes a number, whether or not bit64 or
  zuint is loaded. With neither loaded, as after
  [`readRDS()`](https://rdrr.io/r/base/readRDS.html), the year 2026 was
  read as 0 and `NA` as 0 or 1970; with bit64 loaded,
  [`instant_from_epoch_nanoseconds()`](https://pedrobtz.github.io/zutempo/reference/instant.md)
  rounded ([\#183](https://github.com/pedrobtz/zutempo/issues/183)).
- A field that is given an integer beyond 2^53 that no double equals,
  such as `duration(nanoseconds = )` with 2^53 + 1 as an `integer64`, is
  now a `zutempo_range_error`. It was rounded
  ([\#183](https://github.com/pedrobtz/zutempo/issues/183)).
- A number of a class zutempo does not know, such as those of the units
  and lubridate packages or zuint’s `decimal128`, is now a
  `zutempo_type_error`. Its storage was read as the number, so 5 minutes
  could be 5 hours. Classes that only label or print a number are still
  read ([\#183](https://github.com/pedrobtz/zutempo/issues/183)).

## zutempo 0.1.0

- Initial CRAN release.
- The Temporal types of ECMA-262 as R vectors, in the ISO 8601 calendar:
  [`instant()`](https://pedrobtz.github.io/zutempo/reference/instant.md),
  [`zoned_date_time()`](https://pedrobtz.github.io/zutempo/reference/zoned_date_time.md),
  [`plain_date_time()`](https://pedrobtz.github.io/zutempo/reference/plain_date_time.md),
  [`plain_date()`](https://pedrobtz.github.io/zutempo/reference/plain_date.md),
  [`plain_time()`](https://pedrobtz.github.io/zutempo/reference/plain_time.md),
  [`plain_year_month()`](https://pedrobtz.github.io/zutempo/reference/plain_year_month.md),
  [`plain_month_day()`](https://pedrobtz.github.io/zutempo/reference/plain_month_day.md)
  and
  [`duration()`](https://pedrobtz.github.io/zutempo/reference/duration.md),
  with every member of the pinned specification. Each type’s help page
  has a table from the Temporal member to its R function.
- Arithmetic over the specification’s full ranges with exact 128-bit
  intermediates:
  [`temporal_add()`](https://pedrobtz.github.io/zutempo/reference/temporal_add.md),
  [`temporal_subtract()`](https://pedrobtz.github.io/zutempo/reference/temporal_add.md),
  [`temporal_since()`](https://pedrobtz.github.io/zutempo/reference/temporal_until.md),
  [`temporal_until()`](https://pedrobtz.github.io/zutempo/reference/temporal_until.md),
  [`temporal_round()`](https://pedrobtz.github.io/zutempo/reference/temporal_round.md),
  [`temporal_total()`](https://pedrobtz.github.io/zutempo/reference/temporal_total.md)
  and the `*_compare()` functions, with `relative_to` for calendar
  units. Results match those of the same operation in a browser or in
  Node.js.
- Named IANA time zones from the same database base R reads, fat or
  slim, with Temporal’s `disambiguation` and `offset` rules for clock
  gaps and folds,
  [`temporal_get_time_zone_transition()`](https://pedrobtz.github.io/zutempo/reference/temporal_get_time_zone_transition.md)
  and
  [`zutempo_tz_reset()`](https://pedrobtz.github.io/zutempo/reference/zutempo_tz_reset.md).
  [`zutempo_info()`](https://pedrobtz.github.io/zutempo/reference/zutempo_info.md)
  reports the database in use.
- The `Temporal.Now` functions:
  [`now_instant()`](https://pedrobtz.github.io/zutempo/reference/now_instant.md),
  [`now_time_zone_id()`](https://pedrobtz.github.io/zutempo/reference/now_time_zone_id.md),
  [`now_zoned_date_time_iso()`](https://pedrobtz.github.io/zutempo/reference/now_time_zone_id.md)
  and the plain ones.
- Strings in the format of RFC 9557, with every annotation, in both
  directions: the constructors read them, and
  [`temporal_to_string()`](https://pedrobtz.github.io/zutempo/reference/temporal_to_string.md)
  and [`format()`](https://rdrr.io/r/base/format.html) take the options
  of each type’s [`toString()`](https://rdrr.io/r/base/toString.html).
  [`zutempo_parse()`](https://pedrobtz.github.io/zutempo/reference/zutempo_parse.md)
  reads a character vector as any type, with `NA` for the strings it
  cannot read, and
  [`zutempo_parse_errors()`](https://pedrobtz.github.io/zutempo/reference/zutempo_parse_errors.md)
  lists them.
- Conversions to and from base R: `Date`, `POSIXct`, `POSIXlt` and
  `difftime`. The vectors subset, combine, sort, print and sit in data
  frames, with `vctrs` and `pillar` methods when those packages are
  installed.
- Errors are conditions of class `zutempo_error` and a subclass
  (`zutempo_range_error`, `zutempo_parse_error`, `zutempo_type_error`,
  `zutempo_tz_error`) carrying the index of the first failing element.
- Checked against `temporal-polyfill` and against test262’s Temporal
  tests, and against base R’s UTC offsets for every zone.
