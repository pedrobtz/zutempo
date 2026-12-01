source("common.R"); options(zutempo.tzdir = file.path(R.home("share"), "zoneinfo")); zutempo_tz_reset()
e <- function(expr) tryCatch(format(expr), error = function(e) paste("ERR", class(e)[1], conditionMessage(e)))
a <- zoned_date_time("2026-01-01T00:00[UTC]")
for (z in c("Etc/UTC", "Etc/GMT", "GMT", "Greenwich", "Etc/GMT+0")) { b <- zoned_date_time(sprintf("2026-03-01T00:00[%s]", z)); cat(sprintf("UTC until %-10s largest_unit=day: %-60s equals(same instant): %s\n", z, e(temporal_until(a, b, largest_unit = "day")), temporal_equals(a, temporal_with_time_zone(a, z)))) }
b <- zoned_date_time("2026-03-01T00:00[GMT]"); cat("Etc/GMT until GMT:", e(temporal_until(zoned_date_time("2026-01-01T00:00[Etc/GMT]"), b, largest_unit = "day")), "\n")
