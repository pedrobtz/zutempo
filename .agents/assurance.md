# Assurance

How this package meets the shared `assurance.md` rules. CI checks this
file (r-actions `assurance.yml`), so keep the headings and table
columns as they are.

- **Statuses:** a cell is a fact, `gap #<issue>` or `n/a: <reason>`.
- Written 2026-12-01 from the code at `607900c` (`stage-13-release`), by
  reading each test's assertions, not the design's promises.

## Kinds

`compiled` `untrusted-input` `spec` `lifecycle` `emits`

Evidence, one line per kind:

- compiled: the engine is src/ztp_*.c, the glue src/ztp_r_*.c.
- untrusted-input: user strings (the RFC 9557, duration and
  epoch-nanosecond readers) and TZif bytes read from disk.
- spec: ECMA-262 Temporal at the commit in inst/spec/PINS, RFC 9557 and
  ISO 8601, RFC 8536 TZif and POSIX TZ rules.
- emits: RFC 9557 strings, and base R Date, POSIXct, POSIXlt and difftime
  values.
- lifecycle: no value R holds is an external pointer, ALTREP vector or
  finalizer; every value is a plain vector. The one object that outlives a
  call is the C session zone cache, below.

## Required checks

`Where` names the workflow file under `.github/workflows/` that runs the
check. Add `(own)` when that workflow is the package's own rather than a
call to r-actions.

| Check         | Status | Where              |
| ------------- | ------ | ------------------ |
| sanitizers    | done   | native-checks.yaml |
| valgrind      | done   | native-checks.yaml |
| rchk          | done   | native-checks.yaml |
| gctorture     | done   | gctorture.yaml     |
| analyzers     | done   | native-checks.yaml |
| alloc-failure | gap #137 |                    |
| mutation      | gap #138 |                    |
| fuzz          | done   | fuzz.yaml          |
| fuzz-reach    | done   | fuzz.yaml          |

`fuzz.yaml` sets a `reach-floor` per harness, a little under the share
of all the engine's lines its corpus reached on 2026-12-01: TZif 14.8%
(91.4% of `ztp_tz.c`), RFC 9557 23.3% (100% of `ztp_parse.c`), duration
13.6% (63.5% of `ztp_duration.c`). `mutation` has nothing to run: no C test exists outside R,
here or in zufast. The engine builds without R (the fuzz jobs do it), so a
C test binary of oracle vectors is the way in.

What the fuzz harnesses check beyond "no crash":

- `tools/fuzz/duration.c`: parse, format, parse again to the same 128-bit
  value; `is_valid`; the formatted length under its cap at every
  precision; a consistent error position.
- `tools/fuzz/rfc9557.c`: the fast path against the slow path, field by
  field, for every goal; field ranges after a parse; a consistent error
  position.
- `tools/fuzz/tzif.c`: nothing; memory safety only (a Boundaries gap).

## Boundaries

One row per boundary the package crosses. An oracle knows the answer:

- a conformance suite or test vectors;
- a reference implementation;
- a round trip;
- equivalent inputs compared;
- the bytes the other side received.

"No crash" is not an oracle.

<!-- markdownlint-disable MD013 -->
| Boundary | Oracle | Carried by |
| --- | --- | --- |
| RFC 9557 strings to Instant, decoding | temporal-polyfill `from` results compared exactly; test262's Instant string cases; round trip; the parser's fast path against its slow path | tests/testthat/test-oracle-instant.R, tests/testthat/test-test262.R, tests/testthat/test-strings.R, tests/testthat/test-parse.R, tools/fuzz/rfc9557.c |
| RFC 9557 strings to ZonedDateTime, decoding | polyfill `from` results; test262's ZonedDateTime string cases; the annotation grammar and critical flag against the specification's examples | tests/testthat/test-oracle-zoned-date-time.R, tests/testthat/test-test262.R, tests/testthat/test-strings.R |
| RFC 9557 strings to PlainDate, PlainDateTime and PlainTime, decoding | polyfill `from` results; test262's string cases; round trip; fast path against slow path | tests/testthat/test-oracle-plain-date.R, tests/testthat/test-oracle-plain-date-time.R, tests/testthat/test-oracle-plain-time.R, tests/testthat/test-test262.R, tests/testthat/test-parse.R |
| RFC 9557 strings to PlainYearMonth and PlainMonthDay, decoding | polyfill `from` results; test262's string cases, with the reference-day differences listed in `differences.csv` | tests/testthat/test-oracle-plain-year-month.R, tests/testthat/test-oracle-plain-month-day.R, tests/testthat/test-test262.R |
| Time zone and calendar argument strings, decoding | hand-written known answers; test262's `timezone-string-*` cases | tests/testthat/test-strings.R, tests/testthat/test-test262.R |
| Malformed strings, error position | known byte positions; both parser harnesses check the reported position | tests/testthat/test-strings.R, tools/fuzz/rfc9557.c, tools/fuzz/duration.c |
| ISO 8601 durations, decoding | polyfill `from` results; test262's Duration cases; fuzz round trip | tests/testthat/test-oracle-duration.R, tests/testthat/test-test262.R, tests/testthat/test-duration.R, tools/fuzz/duration.c |
| RFC 9557 and duration strings, hostile input against a reference | the fuzz corpora replayed through temporal-polyfill, accept or reject and the result string compared | gap #140 |
| Epoch nanoseconds decimal string, decoding | known answers at ±8.64e21 and ±1; test262's BigInt constructors up to 2^128 | tests/testthat/test-instant.R, tests/testthat/test-test262.R |
| `integer64` and other packages' numbers, decoding, in every argument that takes a number | bits written by hand from decimal text, checked against bit64's own; the same call with a plain double, or with decimal text where no double is enough; the same table of calls in new processes with bit64, zuint or neither loaded | tests/testthat/test-numbers.R, tests/testthat/test-zuint.R |
| Epoch nanoseconds, encoding | `epochNanoseconds` in the polyfill results | tests/testthat/test-oracle-instant.R, tests/testthat/test-oracle-zoned-date-time.R |
| Epoch nanoseconds as zuint's integers, both ways | the integer computed by zuint's arithmetic, not from text: either side of 2^63 and 2^64 and at both ends of the range, and 500 random instants from their stored seconds and nanoseconds; round trip | tests/testthat/test-zuint.R |
| TZif, fat, decoding | `zdump`'s transitions for 22 zones from pinned tzdata (`tzdata/transitions.tsv`), at every transition, and the offsets after the last one | tests/testthat/test-tz.R |
| TZif, slim, decoding | the same `zdump` table on the slim fixtures; R's own slim database | tests/testthat/test-tz.R |
| POSIX TZ footer rules, decoding | known values for every rule form, version 3 hours included; explicit transitions then the footer against `zdump` | tests/testthat/test-tz.R, tests/testthat/test-tzif-reader.R |
| TZif against the machine's database | base R's `as.POSIXlt()$gmtoff` at every transition ±1 s and every 997th hour from 1900 to 2100; every hour with `ZUTEMPO_EXTENDED_TESTS=true` | tests/testthat/test-agreement.R |
| TZif, malformed bytes | eleven crafted damages, each a `zutempo_tz_error` | tests/testthat/test-tz.R, tests/testthat/test-tzif-reader.R |
| TZif, hostile bytes under the fuzzer | invariants or IANA tzcode's `localtime.c` over the same bytes | gap #141 |
| Date to PlainDate and back | identity over the whole `int32` range; fields against `as.POSIXlt()` | tests/testthat/test-base-r.R |
| POSIXct and POSIXlt to Instant | the exact value rounded half to even, from exact decimal expansions, on 12,000 doubles over every magnitude, ties and the ends of the range | tests/testthat/test-base-r.R, tests/testthat/helper-exact.R |
| Instant to POSIXct | the nearest double, from exact rationals for four vectors and exact decimals for 2,000 instants over every magnitude, both signs | tests/testthat/test-base-r.R, tests/testthat/helper-exact.R |
| ZonedDateTime to and from POSIXct and POSIXlt | base R's fields, offset and `tzone`; the `Etc/GMT` mapping; mixed zones | tests/testthat/test-base-r.R, tests/testthat/test-base-r-zones.R |
| difftime to and from PlainTime and Duration | hand-written known answers | tests/testthat/test-base-r.R, tests/testthat/test-error-branches.R |
| Strings with options, every type, encoding | polyfill `toString` results; test262's `toString` and `toJSON` cases; every oracle result is also compared as its string | tests/testthat/test-oracle-duration.R, tests/testthat/test-test262.R, tests/testthat/test-strings.R |
| Duration strings, encoding | polyfill and test262 results; fuzz round trip and length bound | tests/testthat/test-oracle-duration.R, tools/fuzz/duration.c |
| Temporal arithmetic (`add`, `since`, `until`, `round`, `total`, `with`, `compare`, zoned disambiguation) | polyfill results compared exactly; test262's Temporal tests with the documented differences, and a check that each difference still applies; the polyfill against Node 26's native Temporal by hand (`npm run check-native`) | tests/testthat/test-oracle-duration.R, tests/testthat/test-test262.R, tests/testthat/test-fixtures.R |
<!-- markdownlint-enable MD013 -->

## Objects

One row per object that outlives the call that made it. "Sequences" is
the test of its out-of-order use (abort then read, use after end, use
after free). The guard columns name the test, or say why the guard
cannot apply.

The zone cache is two module statics in `src/ztp_tz_cache.c`. R never
holds a pointer into it: a `zoned_date_time()` keeps identifiers and
every call reloads them through `ztp_zdt_zones_ready()`.

<!-- markdownlint-disable MD013 -->
| Object | Sequences | Fork | Unwind | Owner |
| --- | --- | --- | --- | --- |
| zone session cache (`ztp_tz_cache.c`) | reset under a live vector, then a database without the zone (tests/testthat/test-zoned-date-time.R "the zone cache may be cleared under a vector and it still formats"); an option change evicts and a lookup is kept until a reset (tests/testthat/test-tz.R); an unloaded zone in a table (tests/testthat/test-error-branches.R); growth past 16 entries under ASan (tests/testthat/test-tz.R). A random sequence with unload and reload: gap #143 | n/a: heap memory only; zone files are read whole in R and no descriptor is held | no R call runs between the parser's allocations and the store, and every failure path frees (by reading `ztp_tz.c`); no test makes an allocation fail: gap #137 | module statics, freed by `ztp_tz_cache_reset()` from `zutempo_tz_reset()`, a change of database and `R_unload_zutempo()` |
<!-- markdownlint-enable MD013 -->

## Limits

One row per limit the package enforces. "Straddled by" is the test of
`limit - 1`, `limit` and `limit + 1` on every path that reaches it.

<!-- markdownlint-disable MD013 -->
| Limit | Unit | Straddled by |
| --- | --- | --- |
| Instant range, ±8.64e21 ns, from strings, epoch values and arithmetic | ns | tests/testthat/test-instant.R; test262 `Instant/limits.js`, `fromEpochMilliseconds/limits.js`, `add` and `subtract` `minimum-maximum-instant.js` |
| Instant range from POSIXct | double seconds | gap #144 |
| ISO date range, -271821-04-19 to +275760-09-13 | days | test262 `PlainDate/limits.js`, `argument-string-limits.js`, `add` and `subtract` `limits.js`; tests/testthat/test-arithmetic.R; the Date path in tests/testthat/test-base-r.R |
| PlainDateTime range | ns | test262 `PlainDateTime/limits.js` and its `add`, `subtract`, `round` and string limits; tests/testthat/test-arithmetic.R |
| PlainYearMonth range, -271821-04 to +275760-09 | months | test262 `PlainYearMonth/limits.js`; tests/testthat/test-arithmetic.R, tests/testthat/test-boundary.R |
| ZonedDateTime range (instant range and local date-time limits) | ns | test262 `ZonedDateTime/limits.js` and its fixed-offset and intermediate-date-time cases; tests/testthat/test-error-branches.R |
| PlainTime from difftime, below 24 h | ns | gap #145 |
| Duration years, months and weeks below 2^32 | field value | tests/testthat/test-duration.R; test262 `argument-duration-max` and `argument-duration-out-of-range` |
| Duration time part below 2^53 s, from fields and strings | ns | tests/testthat/test-duration.R, tests/testthat/test-arithmetic.R; test262 `Duration/max.js` |
| Duration time part below 2^53 s, from difftime | seconds | gap #146 |
| Integers a double field holds, all up to 2^53 | integer | tests/testthat/test-numbers.R: 2^53 + 1 in every argument, and 2^53 - 1, 2^53 and 2^53 + 2 in a duration's fields below the second, both signs; tests/testthat/test-zuint.R |
| `rounding_increment`, 1 to 1e9 | count | gap #147 |
| Rounding increment dividing its unit | count | tests/testthat/test-instant.R; test262 `valid-increments`, `invalid-increments` |
| `fractional_second_digits`, 0 to 9 | digits | tests/testthat/test-strings.R, tests/testthat/test-conditions.R; test262 `fractionalseconddigits-*` |
| Fraction digits in strings, at most 9 | digits | tests/testthat/test-duration.R; nine-digit strings in the oracle and test262 |
| Zone identifier length, 47 bytes | bytes | tests/testthat/test-tz.R: 46 and 47 bytes accepted and 48 refused, through a string annotation, `temporal_with_time_zone()` and the `time_zone` argument |
| Input echoed in messages, 40 bytes cut at a character boundary | bytes | tests/testthat/test-boundary.R |
| TZif header counts (`typecnt` 1 to 256, `timecnt` up to 2^20, `charcnt` and `leapcnt` up to 2^16), abbreviation index, offsets below 86,400 s | count, index, seconds | gap #148 |
| POSIX TZ rule fields (abbreviation up to 23 characters, `Jn` 1 to 365, `n` 0 to 365, `M` month, week and weekday, time up to 167 h) | characters, field value | gap #149 |
| Zone cache size | entries | n/a: no cap; one entry per distinct identifier, and only names in the database's index load |
| Duration output buffer, 256 bytes | bytes | tools/fuzz/duration.c asserts the length under the cap at every precision |
<!-- markdownlint-enable MD013 -->
