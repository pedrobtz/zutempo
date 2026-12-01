.libPaths(c(Sys.getenv("HUNT_LIB", "/private/tmp/claude-501/-Users-pbtz-src-github-com-pedrobtz-zutempo/f1f2217e-667e-4755-acc3-210338471e72/scratchpad/hunt/lib"), .libPaths()))
suppressPackageStartupMessages(library(zutempo))
mon <- c(Jan=1,Feb=2,Mar=3,Apr=4,May=5,Jun=6,Jul=7,Aug=8,Sep=9,Oct=10,Nov=11,Dec=12)
# zdump -V -> data.frame(t = transition epoch second, before, after) incl. non-offset changes
zdump_tr <- function(path, lo = 1800, hi = 2200) {
  out <- system2("/usr/sbin/zdump", c("-V", "-c", sprintf("%d,%d", lo, hi), shQuote(path)), stdout = TRUE, stderr = FALSE)
  out <- out[grepl(" UT = ", out)]
  if (!length(out)) return(data.frame(t = numeric(), before = numeric(), after = numeric(), abb_b=character(), abb_a=character(), dst_b = integer(), dst_a = integer()))
  m <- regmatches(out, regexec("  \\w+ (\\w+) +(\\d+) (\\d+):(\\d+):(\\d+) (-?\\d+) UT = .* (\\S+) isdst=(\\d) gmtoff=(-?\\d+)$", out))
  m <- do.call(rbind, m)
  days <- as.numeric(as.Date(sprintf("%04d-%02d-%02d", 2000L, mon[m[,2]], as.integer(m[,3])))) 
  # handle year generally via own days_from_civil
  y <- as.numeric(m[,7]); mo <- mon[m[,2]]; d <- as.numeric(m[,3])
  dfc <- function(y, m, d) { y <- y - (m <= 2); era <- floor(y / 400); yoe <- y - era * 400
    doy <- (153 * (m + ifelse(m > 2, -3, 9)) + 2) %/% 5 + d - 1; doe <- yoe * 365 + yoe %/% 4 - yoe %/% 100 + doy
    era * 146097 + doe - 719468 }
  t <- dfc(y, mo, d) * 86400 + as.numeric(m[,4]) * 3600 + as.numeric(m[,5]) * 60 + as.numeric(m[,6])
  off <- as.numeric(m[,10]); n <- length(t)
  i <- which(diff(t) == 1)
  data.frame(t = t[i + 1], before = off[i], after = off[i + 1], abb_b = m[i,8], abb_a = m[i+1,8], dst_b = as.integer(m[i,9]), dst_a = as.integer(m[i+1,9]))
}
inst_s <- function(s) instant_from_epoch_milliseconds(s * 1000)
zdt_s <- function(s, zone) temporal_to_zoned_date_time_iso(inst_s(s), zone)
ep_s <- function(z) { u <- unclass(z); attributes(u) <- NULL; Re(u) }
ep_ns <- function(z) { u <- unclass(z); attributes(u) <- NULL; Im(u) }
