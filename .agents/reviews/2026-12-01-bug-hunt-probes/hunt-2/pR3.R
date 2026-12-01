source("common.R")
for (dir in c(file.path(R.home("share"), "zoneinfo"), "/usr/share/zoneinfo")) { options(zutempo.tzdir = dir); zutempo_tz_reset(); ids <- zutempo:::ztp_tz_index(dir)$id; best <- NULL
  for (id in ids) { cur <- zdt_s(-1e10, id); tr <- numeric(); repeat { nx <- temporal_get_time_zone_transition(cur, "next"); if (is.na(nx) || ep_s(nx) > 2.2e9) break; tr <- c(tr, ep_s(nx)); cur <- nx }
    if (length(tr) > 1) { d <- min(diff(tr)); best <- rbind(best, data.frame(id, hours = d / 3600, at = format(as.POSIXct(tr[which.min(diff(tr))], tz = "UTC")))) } }
  cat(dir, "\n"); print(head(best[order(best$hours), ], 6)) }
