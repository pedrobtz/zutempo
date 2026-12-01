# The time zone database (design 8): where it is read from, which
# identifiers it has, and loading zones into the engine's session cache.
# The engine parses TZif bytes and holds the cache; this file does every
# part that touches the file system, so the C side stays portable.

ztp_tz_state <- new.env(parent = emptyenv())

# The lookup of design 8.1, done again only when the settings that decide
# it change (the option and TZDIR) or zutempo_tz_reset() is called: every
# call that takes a zone asks for it, and finding the directory reads
# version files.
ztp_tz_lookup <- new.env(parent = emptyenv())

ztp_tz_candidates <- function() {
  key <- paste(
    format(getOption("zutempo.tzdir", "")),
    Sys.getenv("TZDIR", ""),
    sep = "\r"
  )
  if (identical(ztp_tz_lookup[["key"]], key)) {
    return(ztp_tz_lookup[["found"]])
  }
  found <- ztp_tz_find()
  ztp_tz_lookup[["key"]] <- key
  ztp_tz_lookup[["found"]] <- found
  found
}

# The directories to try, in the order of design 8.1, as a list with the
# directory that exists first (or NA) and everything tried.
ztp_tz_find <- function() {
  tried <- character()
  opt <- getOption("zutempo.tzdir")
  # A directory that does not exist falls through to the next candidate
  # (design 8.1); a value that is not one string is a mistake (#164).
  if (
    !is.null(opt) && !(is.character(opt) && length(opt) == 1L && !is.na(opt))
  ) {
    stop_zutempo(
      "the option `zutempo.tzdir` must be a single string or NULL",
      kind = "type",
      option = "zutempo.tzdir"
    )
  }
  if (!is.null(opt)) {
    tried <- c(tried, ztp_tz_special_dir(opt))
  }
  env <- Sys.getenv("TZDIR", unset = NA_character_)
  if (!is.na(env) && nzchar(env)) {
    tried <- c(tried, ztp_tz_special_dir(env))
  }
  r_copy <- file.path(R.home("share"), "zoneinfo")
  platform <- ztp_tz_platform()
  if (platform == "windows") {
    tried <- c(tried, r_copy)
  } else if (platform == "Darwin") {
    # R's own copy first, as base R reads it (and OlsonNames() lists it)
    # even when the system's is newer, though ?timezones says otherwise.
    tried <- c(tried, r_copy, "/var/db/timezone/zoneinfo")
  } else {
    tried <- c(tried, "/usr/share/zoneinfo", r_copy)
  }
  tried <- unique(tried)
  found <- ztp_dir_exists(tried)
  list(
    dir = if (any(found)) tried[which(found)[1L]] else NA_character_,
    tried = tried
  )
}

# The platform that decides the candidates: "windows", else the system's
# name ("Darwin", "Linux", ...). Thin wrappers over base R, so the tests
# can mock every branch of the lookup on any machine.
ztp_tz_platform <- function() {
  if (.Platform[["OS.type"]] == "windows") {
    "windows"
  } else {
    Sys.info()[["sysname"]]
  }
}

ztp_dir_exists <- function(paths) {
  dir.exists(paths)
}

# R's special values for TZDIR.
ztp_tz_special_dir <- function(x) {
  switch(
    x,
    internal = file.path(R.home("share"), "zoneinfo"),
    macOS = "/var/db/timezone/zoneinfo",
    x
  )
}

# The tzdata version of a database: +VERSION (macOS), VERSION (R's copy)
# or the "# version" line of tzdata.zi; NA when none says.
ztp_tz_version <- function(dir) {
  if (is.na(dir) || !dir.exists(dir)) {
    return(NA_character_)
  }
  for (f in c("+VERSION", "VERSION")) {
    path <- file.path(dir, f)
    if (file.exists(path)) {
      v <- trimws(readLines(path, n = 1L, warn = FALSE))
      if (length(v) && nzchar(v)) {
        return(v)
      }
    }
  }
  zi <- file.path(dir, "tzdata.zi")
  if (file.exists(zi)) {
    first <- readLines(zi, n = 1L, warn = FALSE)
    if (grepl("^# version ", first)) {
      return(sub("^# version ", "", first))
    }
  }
  NA_character_
}

# Files that are not zones.
ztp_tz_excluded <- function(rel) {
  base <- basename(rel)
  grepl("^(right|posix)/", rel) |
    base %in%
      c(
        "posixrules",
        "localtime",
        "+VERSION",
        "VERSION",
        "tzdata.zi",
        "leapseconds",
        "leap-seconds.list",
        "Factory",
        "SECURITY",
        "README"
      ) |
    grepl("\\.(tab|zi|list)$", base)
}

# The identifiers of a database: one directory walk per session (design
# 8.3), as a data frame of the identifier in the database's case and its
# ASCII-lower-cased form.
ztp_tz_index <- function(dir) {
  rel <- list.files(
    dir,
    recursive = TRUE,
    all.files = FALSE,
    include.dirs = FALSE
  )
  rel <- rel[!ztp_tz_excluded(rel)]
  data.frame(id = rel, lower = tolower(rel), stringsAsFactors = FALSE)
}

# The current state, rebuilt when the option or TZDIR makes the lookup
# land on another directory (design 8.4). The key is the directory found,
# not the settings, so a TZDIR that names the directory already in use
# keeps the cache. A TZDIR that names another one does clear it, on
# purpose: on macOS, base R's Sys.timezone() sets TZDIR to
# /var/db/timezone/zoneinfo as a side effect, and zutempo follows it to
# stay on the database base R formats with (documented in
# ?zutempo_tz_reset).
ztp_tz_current <- function() {
  found <- ztp_tz_candidates()
  key <- if (is.na(found[["dir"]])) "" else found[["dir"]]
  if (!identical(ztp_tz_state[["key"]], key)) {
    ztp_tz_reset_state()
    ztp_tz_state[["key"]] <- key
    ztp_tz_state[["dir"]] <- found[["dir"]]
    ztp_tz_state[["tried"]] <- found[["tried"]]
    ztp_tz_state[["version"]] <- ztp_tz_version(found[["dir"]])
    ztp_tz_state[["index"]] <- if (is.na(found[["dir"]])) {
      NULL
    } else {
      ztp_tz_index(found[["dir"]])
    }
  }
  ztp_tz_state
}

ztp_tz_reset_state <- function() {
  .Call(C_ztp_r_tz_reset)
  rm(list = ls(ztp_tz_state, all.names = TRUE), envir = ztp_tz_state)
  invisible()
}

#' Forget the parsed time zones
#'
#' zutempo reads the time zone database the way base R does, and keeps the
#' zones it has parsed for the session. The cache clears by
#' itself when the option `zutempo.tzdir` or the `TZDIR` variable changes;
#' `zutempo_tz_reset()` clears it on demand, and looks for the database
#' again, for a database that appeared or changed under a running session.
#'
#' On macOS, base R's `Sys.timezone()` sets `TZDIR` to the system's
#' database the first time it runs. zutempo follows `TZDIR`, so that it
#' reads the database base R formats with. The first call that reads the
#' system zone, such as `now_time_zone_id()` or a conversion with
#' `tz = ""`, can therefore move zutempo from R's own copy to the system's
#' and clear the cache. [zutempo_info()] shows the database in use.
#'
#' @return `NULL`, invisibly.
#' @examples
#' zutempo_tz_reset()
#' @export
zutempo_tz_reset <- function() {
  rm(list = ls(ztp_tz_lookup, all.names = TRUE), envir = ztp_tz_lookup)
  ztp_tz_reset_state()
  invisible(NULL)
}

# Resolve a time zone string: ParseTemporalTimeZoneString first, so an
# ISO string such as "2026-03-07T12:00+01:00" names its zone; then "UTC"
# and offsets through the engine, named zones through the index, loading
# the file on first use. Returns the identifier as Temporal writes it; a
# name not in the database is a zutempo_tz_error naming the directories
# tried.
ztp_tz_ensure <- function(id, index = NULL) {
  id <- .Call(C_ztp_r_time_zone_string, id, index)
  if (grepl("^[+-]", id) || tolower(id) == "utc") {
    return(.Call(C_ztp_r_zone_normalise, id))
  }
  state <- ztp_tz_current()
  if (is.null(state[["index"]])) {
    stop_zutempo(
      sprintf(
        "no time zone database was found for \"%s\"; looked in %s",
        id,
        paste(state[["tried"]], collapse = ", ")
      ),
      kind = "tz",
      index = index
    )
  }
  hit <- match(tolower(id), state[["index"]][["lower"]])
  if (is.na(hit)) {
    stop_zutempo(
      sprintf(
        "time zone \"%s\" is not in the database at %s",
        id,
        state[["dir"]]
      ),
      kind = "tz",
      index = index
    )
  }
  canonical <- state[["index"]][["id"]][hit]
  if (!.Call(C_ztp_r_tz_loaded, canonical)) {
    path <- file.path(state[["dir"]], canonical)
    # A file removed or damaged after the index was built is a tz error
    # that names the zone and the element (#164).
    fail <- function(why) {
      stop_zutempo(
        sprintf("cannot read time zone \"%s\" from %s: %s", id, path, why),
        kind = "tz",
        index = index
      )
    }
    size <- file.size(path)
    if (is.na(size)) {
      fail("the file is missing")
    }
    bytes <- tryCatch(
      readBin(path, "raw", n = size),
      error = function(e) fail(conditionMessage(e)),
      warning = function(w) fail(conditionMessage(w))
    )
    tryCatch(
      .Call(C_ztp_r_tz_load, canonical, bytes),
      zutempo_tz_error = function(e) fail(conditionMessage(e))
    )
  }
  canonical
}

# The zone table of a zoned_date_time(), with every identifier loaded: the
# cache may have been cleared since the vector was made.
ztp_zdt_zones_ready <- function(x) {
  zones <- ztp_zdt_zones(x)
  if (length(zones)) {
    ztp_tz_ensure_all(zones)
  }
  zones
}

# Every distinct identifier of a character vector, resolved; NA stays NA.
ztp_tz_ensure_all <- function(ids) {
  out <- ids
  for (id in unique(ids[!is.na(ids)])) {
    out[!is.na(ids) & ids == id] <- ztp_tz_ensure(
      id,
      index = which(!is.na(ids) & ids == id)[1L]
    )
  }
  out
}

# Whether the database's files carry explicit transitions far into the
# future ("fat") or stop at the last rule change ("slim", design 0), read
# off a zone with DST rules; NA without a database or such a zone.
ztp_tz_form <- function() {
  state <- ztp_tz_current()
  if (is.null(state[["index"]])) {
    return(NA_character_)
  }
  for (zone in c("America/New_York", "Europe/London", "Australia/Sydney")) {
    if (tolower(zone) %in% state[["index"]][["lower"]]) {
      id <- ztp_tz_ensure(zone)
      last <- .Call(C_ztp_r_tz_last_explicit, id)
      if (is.na(last)) {
        next
      }
      return(
        if (last >= as.numeric(as.POSIXct("2030-01-01", tz = "UTC"))) {
          "fat"
        } else {
          "slim"
        }
      )
    }
  }
  NA_character_
}
