source("common.R")
for (d in c("db2", "db2fat")) { options(zutempo.tzdir = normalizePath(d)); zutempo_tz_reset()
for (z in c("Test/Perm", "Test/Perm2", "Test/Perm3")) {
  x <- zoned_date_time(sprintf("2030-06-01T00:00[%s]", z)); cat(d, z, format(x), "\n")
  for (dir in c("next", "previous")) { y <- x; for (i in 1:3) { y <- temporal_get_time_zone_transition(y, dir); if (is.na(y)) { cat("   ", dir, "NA\n"); break }
     cat("   ", dir, format(y), " offset 1ns before:", offset(temporal_subtract(y, duration(nanoseconds = 1))), "\n") } }
  cat("   hours_in_day 2031-01-01:", hours_in_day(zoned_date_time(sprintf("2031-01-01T12:00[%s]", z))), "\n")
}}
