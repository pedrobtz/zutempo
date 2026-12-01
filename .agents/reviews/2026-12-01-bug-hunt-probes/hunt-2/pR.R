source("common.R"); source("tzif.R")
dir <- normalizePath("db5"); options(zutempo.tzdir = dir)
set.seed(42); res <- list(); nz <- 60
gaps <- list(c(1, 30), c(20, 72), c(26, 200))   # hours between transitions: tight, about a day, more than a day
maxoff <- c(20, 20, 14, 3)
summary_rows <- list()
for (cfg in 1:6) { g <- gaps[[(cfg - 1) %% 3 + 1]]; mo <- if (cfg <= 3) 20 else 3
  nbad <- 0; ntot <- 0; ex <- NULL
  for (k in 1:nz) {
    n <- 6; times <- 1e9 + cumsum(sample(g[1]:g[2], n, TRUE) * 3600); offs <- sample(seq(-mo * 3600, mo * 3600, by = 900), n + 1, TRUE)
    while (any(diff(offs) == 0)) offs <- sample(seq(-mo * 3600, mo * 3600, by = 900), n + 1, TRUE)
    id <- sprintf("R/c%dz%02d", cfg, k); types <- lapply(offs, function(o) c(o, 0, 0))
    write_zone(dir, id, tzif(2, times, seq_len(n), types, abb("XX"))); zutempo_tz_reset(); zutempo:::ztp_tz_ensure(id)
    off_at <- function(u) offs[findInterval(u, times) + 1]
    l <- seq(times[1] - 30 * 3600, times[n] + 30 * 3600, by = 900)
    got <- .Call(zutempo:::C_ztp_r_tz_possible, id, as.integer(l %/% 86400), (l %% 86400) * 1e9)
    for (j in seq_along(l)) { cand <- sort(unique(l[j] - offs)); cand <- cand[off_at(cand) == l[j] - cand]; g1 <- Re(got[[j]]); ntot <- ntot + 1
      if (!identical(as.numeric(g1), as.numeric(cand))) { nbad <- nbad + 1; if (is.null(ex)) ex <- sprintf("%s local %s: got %d candidates, brute force %d (transitions %s h apart, offsets %s h)", id, format(as.POSIXct(l[j], tz = "UTC")), length(g1), length(cand), paste(diff(times) / 3600, collapse = ","), paste(offs / 3600, collapse = ",")) } }
  }
  cat(sprintf("spacing %d-%d h, |offset| <= %d h: %d of %d local times differ from brute force\n", g[1], g[2], mo, nbad, ntot)); if (!is.null(ex)) cat("   e.g.", ex, "\n")
}
