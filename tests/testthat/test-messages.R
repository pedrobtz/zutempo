# The wording of zutempo's conditions. Other tests assert on classes and
# fields (design 10); these snapshots catch a garbled message, a lost
# "(element n)" or a wrong byte position in the text.

test_that("a range error names the failing element", {
  expect_snapshot(
    plain_date(c(2026, 2026), 2, c(28, 31), overflow = "reject"),
    error = TRUE
  )
})

test_that("a parse error names the element and the byte", {
  expect_snapshot(plain_date(c("2026-01-31", "2026-13-01")), error = TRUE)
  expect_snapshot(duration("P1Y1Q"), error = TRUE)
  expect_snapshot(plain_date("2026-01-31[!foo=bar]"), error = TRUE)
  expect_snapshot(
    zoned_date_time("2026-03-07T12:00+01:00:5[+01:00]"),
    error = TRUE
  )
})

test_that("a number that a field does not take says why (#183)", {
  expect_snapshot(
    duration(nanoseconds = int64_storage(c("1", "9007199254740993"))),
    error = TRUE
  )
  expect_snapshot(
    duration(hours = structure(5, class = "units")),
    error = TRUE
  )
  expect_snapshot(
    instant_from_epoch_nanoseconds(strrep("9", 39)),
    error = TRUE
  )
})

test_that("a type error names the option and its choices", {
  expect_snapshot(
    temporal_round(plain_time("12:00"), "minute", rounding_mode = "up"),
    error = TRUE
  )
  expect_snapshot(temporal_round(plain_time("12:00")), error = TRUE)
})

test_that("tz errors name the zone and where it was looked for", {
  with_tzdir(tz_fixture_dir("slim"), {
    expect_snapshot(
      zoned_date_time("2026-03-07T12:00[Europe/Atlantis]"),
      error = TRUE,
      transform = function(x) gsub(tz_fixture_dir("slim"), "<fixtures>", x)
    )
  })
  expect_snapshot(
    .Call(zutempo:::C_ztp_r_tz_rule_utoff, "nonsense,,", 0),
    error = TRUE
  )
})

test_that("a damaged TZif file's tz error says what is wrong with it", {
  withr::defer(zutempo_tz_reset())
  expect_snapshot(tzif_load_damaged("too short for a header"), error = TRUE)
  expect_snapshot(
    tzif_load_damaged("a header with a bad version"),
    error = TRUE
  )
  expect_snapshot(tzif_load_damaged("empty"), error = TRUE)
  expect_snapshot(
    tzif_load_damaged("truncated in the 32-bit block"),
    error = TRUE
  )
  expect_snapshot(
    tzif_load_damaged("a second header without its magic"),
    error = TRUE
  )
  expect_snapshot(
    tzif_load_damaged("truncated in the 64-bit block"),
    error = TRUE
  )
  expect_snapshot(tzif_load_damaged("transitions not ascending"), error = TRUE)
  expect_snapshot(
    tzif_load_damaged("a transition type past the types"),
    error = TRUE
  )
  expect_snapshot(
    tzif_load_damaged("an abbreviation index past the characters"),
    error = TRUE
  )
  expect_snapshot(
    tzif_load_damaged("a footer without its closing newline"),
    error = TRUE
  )
  expect_snapshot(
    tzif_load_damaged("a footer that is not a TZ rule"),
    error = TRUE
  )
})

test_that("a mismatched offset is shown with its fraction of a second", {
  with_tzdir(tz_fixture_dir("slim"), {
    expect_snapshot(
      zoned_date_time("2026-03-07T12:00+00:00:00.120[Europe/Dublin]"),
      error = TRUE
    )
  })
})

test_that("with no database, the tz error lists every directory tried", {
  withr::local_options(list(zutempo.tzdir = NULL))
  withr::local_envvar(TZDIR = NA)
  local_mocked_bindings(
    ztp_tz_platform = function() "Linux",
    ztp_dir_exists = function(paths) rep(FALSE, length(paths))
  )
  zutempo_tz_reset()
  withr::defer(zutempo_tz_reset())
  expect_snapshot(
    zoned_date_time(c("2026-03-07T12:00[UTC]", "2026-03-07T12:00[Asia/Tokyo]")),
    error = TRUE,
    transform = function(x) gsub(R.home("share"), "<R_SHARE>", x, fixed = TRUE)
  )
})

test_that("an error raised in the C glue carries its index in the text", {
  expect_snapshot(ztp_probe_fail("range", 3), error = TRUE)
  expect_snapshot(ztp_probe_fail("range", 0), error = TRUE)
})
