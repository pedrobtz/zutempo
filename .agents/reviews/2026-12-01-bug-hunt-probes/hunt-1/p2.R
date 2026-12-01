source("setup.R")
cat("gmp:", requireNamespace("gmp", quietly=TRUE), "\n")
library(gmp)
# exact: double seconds -> ns half-even
exact_ns <- function(s) { q <- as.bigq(s) * 1000000000L; fl <- as.bigz(numerator(q) %/% denominator(q)); r <- q - fl; h <- as.bigq(1,2); if (r > h || (r == h && (fl %% 2) == 1)) fl <- fl + 1; as.character(fl) }
set.seed(1)
vals <- c(0.1, -0.1, 1.5e-9, 2.5e-9, -2.5e-9, 0.5e-9, -0.5e-9, 1e-10, 1764547200.123456789, -1764547200.123456789, 8.64e12, -8.64e12, 8.64e12-1e-3, 1e9+0.5e-9, 0.9999999995, -0.9999999995, 1.9999999995, runif(2000, -8.64e12, 8.64e12), runif(2000,-10,10), runif(2000, -1e-8, 1e-8), (sample(1e6, 500) + 0.5)*2^-20, .Machine$double.xmin, -.Machine$double.xmin, 4.9e-324, -0)
got <- epoch_nanoseconds(instant(.POSIXct(vals, tz="UTC")))
exp <- vapply(vals, exact_ns, "")
bad <- which(got != exp)
cat("from_seconds mismatches:", length(bad), "\n"); if (length(bad)) print(head(data.frame(v=sprintf("%.17g", vals[bad]), got=got[bad], exp=exp[bad]), 20))
# back: instant -> nearest double
ns <- c("1", "-1", "123456789012345678", "-123456789012345678", "8640000000000000000000", "-8640000000000000000000", "8639999999999999999999", "1764547200123456789", "9007199254740993000000000","4503599627370497500000000", as.character(as.bigz(round(runif(3000, -8.64e21, 8.64e21))) + sample(1000, 3000, TRUE)), as.character(sample(1e9,1000)))
ns <- ns[abs(as.bigz(ns)) <= as.bigz("8640000000000000000000")]
i <- instant_from_epoch_nanoseconds(ns)
stopifnot(identical(epoch_nanoseconds(i), ns))
got <- as.double(as.POSIXct(i))
# nearest double to ns/1e9: check via exact comparison with neighbors
chk <- vapply(seq_along(ns), function(k) { q <- as.bigq(as.bigz(ns[k]), 1000000000L); g <- got[k]; d0 <- abs(as.bigq(g) - q)
  up <- g + abs(g)*.Machine$double.eps; dn <- g - abs(g)*.Machine$double.eps
  # true neighbours
  nb <- c(nextafter_up <- g + 2^(floor(log2(abs(g)))-52), g - 2^(floor(log2(abs(g)))-52), g - 2^(floor(log2(abs(g)))-53))
  ok <- TRUE
  for (b in nb) { if (b == g) next; d <- abs(as.bigq(b) - q); if (d < d0) ok <- FALSE; if (d == d0) { # tie: g must be even mantissa
       m <- g / 2^(floor(log2(abs(g)))-52); if (m %% 2 != 0) ok <- FALSE } }
  ok }, TRUE)
cat("to_seconds mismatches:", sum(!chk), "\n"); if (any(!chk)) print(head(data.frame(ns=ns[!chk], got=sprintf("%.17g", got[!chk]))))
# specials
t(instant(.POSIXct(c(NA, NaN, Inf, -Inf), tz="UTC")))
t(instant(.POSIXct(8.64e12+1e-3, tz="UTC")))
t(instant(.POSIXct(1L, tz="UTC")))
t(instant(as.POSIXlt("2026-03-07 12:00:00", tz="Europe/Lisbon")))
t(instant(structure(1.5, class=c("POSIXct","POSIXt"))))
t(plain_date(structure(1L, class="Date")))
t(plain_date(as.Date(c(0.5, -0.5, NA, 1e8, -100000001))))
t(plain_date(as.Date(1e8+1)))
t(plain_date(as.Date(Inf))); t(plain_date(as.Date(-Inf)));t(plain_date(as.Date(NaN)))
t(as.Date(plain_date(c("-271821-04-19","+275760-09-13", NA))))
t(unclass(as.Date(plain_date(c("-271821-04-19","+275760-09-13", NA)))))
# difftime
t(duration(as.difftime(90, units="mins")))
t(duration(as.difftime(c(1.5, NA, -0.1), units="weeks")))
t(duration(as.difftime(0.1, units="secs")))
t(duration(as.difftime(1e-10, units="secs")))
t(duration(as.difftime(2^53*4, units="secs")))
t(duration(as.difftime(2^53, units="secs")))
t(duration(as.difftime(2^53+2, units="secs")))
t(duration(as.difftime(Inf, units="secs")))
t(duration(as.difftime(1L, units="days")))
t(duration(as.difftime(1, units="auto")))
t(plain_time(as.difftime(c(0, 86399.999999999, 12.5*3600), units="secs")))
t(plain_time(as.difftime(24, units="hours")))
t(plain_time(as.difftime(-1e-10, units="secs")))
t(plain_time(as.difftime(86400-1e-11, units="secs")))
t(plain_time(as.difftime(0.5, units="days")))
t(temporal_to_difftime(plain_time(c("12:30", NA, "23:59:59.999999999"))))
t(sprintf("%.17g", temporal_to_difftime(plain_time("23:59:59.999999999"))))
t(temporal_to_difftime(duration(c("PT1.5S", "P1D", NA, "-PT0.000000001S"))))
t(temporal_to_difftime(duration("P1M")))
t(temporal_to_difftime(duration("P1M"), relative_to="2026-02-01"))
t(temporal_to_difftime(1))
t(temporal_to_difftime(plain_time("12:30"), units="mins"))
