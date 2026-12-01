source("common.R"); source("tzif.R")
dir <- normalizePath("db1"); options(zutempo.tzdir = dir)
footers <- c("EST5EDT,M3.2.0,M11.1.0", "<+1030>-10:30<+11>-11,M10.1.0,M4.1.0", "IST-1GMT0,M10.5.0,M3.5.0/1",
 "<-02>2<-01>,M3.5.0/-1,M10.5.0/0", "EET-2EEST,M3.4.4/50,M10.4.4/50", "<-06>6<-05>,M9.1.6/22,M4.1.6/22",
 "EST5EDT,J60/2,J300/2", "EST5EDT,59/2,300/2", "EST5EDT,J59,J365", "EST5EDT,J1,J60", "EST5EDT,0,365", "EST5EDT,60/0,364/23",
 "XXX3YYY,0/0,J365/25", "<+0330>-3:30<+0430>,J79/24,J263/24", "AAA5BBB,M2.5.0,M2.5.6/3", "AAA5BBB,M2.4.3,M2.5.3", "AAA5BBB,M1.1.0/0,M12.5.6/23",
 "AAA-12BBB,M4.5.0/167,M9.1.0/-167", "AAA-12BBB-13,M10.5.0/167,M3.1.0/-167", "AAA-23:59:59BBB-22:59:59,M3.2.0,M11.1.0", "AAA23:59:59BBB,M3.2.0,M11.1.0",
 "WGT3WGST,M3.5.0/-2,M10.5.0/-1", "<+13>-13", "<-0330>3:30:15<-02>2:10:05,M6.5.3/1:30:30,M8.1.1/2:02:02", "A5B,M3.2.0,M11.1.0",
 "AAA5BBB4:30,M3.2.0/2:00:00,M11.1.0/2", "EST+5EDT+4,M3.2.0/+2,M11.1.0/+2", "CST6CDT,M12.1.0,M1.5.0", "CST6CDT,M11.1.0,M3.2.0", "AAA0BBB-2,M3.5.0/1,M10.5.0/3",
 "AAA5BBB,J365/23,J1/1", "AAA5BBB,364,0/3")
years <- c(1890:1892, 1969:1972, 2023:2032, 2399:2401, 9990:9997)
dfc <- function(y) as.numeric(as.Date(sprintf("%04d-01-01", y))) * 86400
grid <- unlist(lapply(years, function(y) seq(dfc(y), dfc(y + 1) - 1, by = 1800)))
bad <- 0
for (k in seq_along(footers)) {
  id <- sprintf("F/z%02d", k); p <- write_zone(dir, id, tzif(3, footer = footers[k], types = list(c(0, 0, 0)), abbrs = abb("XXX")))
}
zutempo_tz_reset()
for (k in seq_along(footers)) {
  id <- sprintf("F/z%02d", k); p <- file.path(dir, id)
  py <- system2("python3", c("-I", "pyoff.py", p), input = format(grid, scientific = FALSE, trim = TRUE), stdout = TRUE)
  py <- do.call(rbind, strsplit(py, " "))
  z <- tryCatch(zdt_s(grid, id), error = function(e) { cat("LOAD FAIL", footers[k], conditionMessage(e), "\n"); NULL })
  if (is.null(z)) { cat("   python says:", py[1, ], "\n"); next }
  off <- offset_nanoseconds(z) / 1e9
  w <- which(off != suppressWarnings(as.numeric(py[, 1])) | is.na(suppressWarnings(as.numeric(py[,1]))))
  if (length(w)) { bad <- bad + 1; cat("OFFSET MISMATCH", footers[k], length(w), "of", length(grid), "\n")
    print(head(data.frame(t = grid[w], iso = format(as.POSIXct(grid[w], tz = "UTC")), zutempo = off[w], py = py[w, 1]), 6)) }
  # transitions consistency: scan grid for offset changes -> bisect to second -> compare to next/previous
  ch <- which(diff(off) != 0 & diff(grid) == 1800)
  tr <- vapply(ch, function(i) { lo <- grid[i]; hi <- grid[i + 1]; while (hi - lo > 1) { mid <- (lo + hi) %/% 2; if (offset_nanoseconds(zdt_s(mid, id)) / 1e9 == off[i]) lo <- mid else hi <- mid }; hi }, numeric(1))
  if (length(tr)) {
    nx <- ep_s(temporal_get_time_zone_transition(zdt_s(tr - 1, id), "next"))
    nx0 <- ep_s(temporal_get_time_zone_transition(zdt_s(tr - 1800, id), "next"))
    pv <- ep_s(temporal_get_time_zone_transition(zdt_s(tr + 1, id), "previous"))
    pv0 <- ep_s(temporal_get_time_zone_transition(zdt_s(tr + 1800, id), "previous"))
    if (!identical(nx, tr) || !identical(pv, tr) || !identical(nx0, tr) || !identical(pv0, tr)) { bad <- bad + 1; cat("TRANSITION MISMATCH", footers[k], "\n"); w <- which(nx != tr | pv != tr | is.na(nx) | is.na(pv)| nx0 != tr | pv0 != tr); print(head(data.frame(tr = tr[w], iso = format(as.POSIXct(tr[w], tz = "UTC")), nx = nx[w], pv = pv[w], nx0=nx0[w], pv0=pv0[w]))) }
    # from exactly on a transition: next must be the following one, previous the preceding one
    nn <- ep_s(temporal_get_time_zone_transition(zdt_s(tr, id), "next")); pp <- ep_s(temporal_get_time_zone_transition(zdt_s(tr, id), "previous"))
    sameyear <- which(diff(tr) < 370 * 86400)
    if (any(nn[sameyear] != tr[sameyear + 1]) || any(pp[sameyear + 1] != tr[sameyear])) { bad <- bad + 1; cat("ON-TRANSITION MISMATCH", footers[k], "\n") }
  }
  # every next transition must change the offset
  st <- zdt_s(dfc(2024), id); for (j in 1:6) { st2 <- temporal_get_time_zone_transition(st, "next"); if (is.na(st2)) break
    b <- offset_nanoseconds(zdt_s(ep_s(st2) - 1, id)); a <- offset_nanoseconds(st2); if (a == b) { bad <- bad + 1; cat("NO-CHANGE TRANSITION", footers[k], temporal_to_string(st2), "\n"); break }; st <- st2 }
  if (!length(tr)) { st2 <- temporal_get_time_zone_transition(zdt_s(dfc(2024), id), "next"); cat("  (no offset changes on grid:", footers[k], "next:", format(st2), ")\n") }
}
cat("bad", bad, "\n")
