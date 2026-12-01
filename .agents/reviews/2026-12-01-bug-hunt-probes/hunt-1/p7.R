source("setup.R")
z <- zoned_date_time(c("2026-03-07T12:00:00.000000001[UTC]", "2026-03-07T12:00:00.000000002[UTC]", "2026-03-07T12:00:00.000000001[UTC]","2026-03-07T12:00:00.123456789[UTC]","2026-03-07T12:00:00.123456788[UTC]", "+275760-09-13T00:00:00[UTC]", "+275760-09-12T23:59:59.999999999[UTC]", "-271821-04-20T00:00:00.000000001[UTC]", "-271821-04-20T00:00:00.000000002[UTC]"))
t(length(unique(z))); t(sum(!duplicated(z)))
t(paste(format(unclass(z), digits=17)))
op <- options(OutDec=",", scipen=-5, digits=3); t(length(unique(z))); options(op)
op <- options(scipen=100); t(length(unique(z))); options(op)
x <- zoned_date_time(c("2026-03-07T12:00[Asia/Calcutta]", "2026-03-07T12:00[Asia/Kolkata]", "2026-03-07T06:30[UTC]"))
t(unique(x)); t(x[!duplicated(x)]); t(duplicated(x)); t(anyDuplicated(x)); t(x %in% x[3]); t(match(x[3], x)); t(table(x)); t(levels(factor(x))); t(split(1:3, x)); t(tapply(1:3, x, sum)); t(unique(data.frame(x=x))); t(duplicated(data.frame(x=x)))
t({names(x) <- c("p","q","r"); names(x)}); t(x["q"]); t(x[["q"]]); t(attributes(x)); t(names(x[2])); t(names(c(x,x))); t(attributes(x[2:3]))
i <- instant(c("2026-03-07T12:00:00Z","2026-03-07T13:00:00Z")); t({names(i) <- c("a","b"); i["b"]}); t(names(c(i,i))); t(names(temporal_add(i, "PT1H"))); t(names(epoch_milliseconds(i)))
pdt <- plain_date_time(c(a="2026-03-07T12:00:00", b="2026-03-07T13:00:00")); t(names(pdt)); 
# durations
d <- duration(c("PT1H","PT90M","PT59M","P1D","PT25H"))
t(sort(d)); if (requireNamespace("vctrs")) { t(vctrs::vec_sort(d)); t(vctrs::vec_order(d)); t(order(d)) ; t(vctrs::vec_sort(duration(c("P1Y","P13M")))); t(vctrs::vec_unique(duration(c("PT1.5S", NA, NA)))); t(vctrs::vec_equal(duration("PT60M"), duration("PT1H"))) }
if (requireNamespace("dplyr")) { tb <- tibble::tibble(d=d, k=1:5); t(dplyr::arrange(tb, d)); t(dplyr::slice_min(tb, d)); t(dplyr::summarise(tb, m = min(d))) }
a <- duration(seconds=9007199, nanoseconds=254740993); b <- duration(seconds=9007199, nanoseconds=254740992)
t(a > b); t(a == b); t(duration_compare(a, b)); t(a <= b); t(order(c(a,b))); t(sort(c(a,b))); t(xtfrm(c(a,b)) |> sprintf(fmt="%.17g"))
a <- duration(days=105, nanoseconds=1); b <- duration(days=105); t(a > b); t(duration_compare(a,b)); t(rank(c(a,b))); t(max(a,b))
e <- c(duration(seconds=1, milliseconds=500), duration(seconds=1, microseconds=500000), duration("PT1.5S")); t(unclass(e)$milliseconds); t(e == e[1]); t(duplicated(e)); t(unique(e)); t(temporal_to_string(e))
t(duration("PT1H") == "PT1H"); t("PT1H" == duration("PT1H")); t(duration("PT1H") == 1); t(duration("PT1H") < "PT2H"); t(duration("PT1H") != NA); t(duration(c("PT1H", NA)) < duration("PT2H")); t(duration("P1D") < duration("PT25H")); t(duration("P1D") == duration("PT24H"))
t(d[["years"]]); t(d[[10]]); t(d[[c(1,2)]]); t(d[1:2, 1]); t(d[d > "PT1H"]); t(d[NA]); t(d[-10]); t(d[1.9]); t(d[c(-1, 1)])
t(median(d)); t(mean(d)); t(range(d)); t(rev(d)); t(seq_along(d)); t(diff(d)); t(summary(d)); t(is.na(d) <- 2); t(d); t(which(is.na(d))); t(ifelse(is.na(d), 1, 2)); t(levels(factor(d))); t(paste(d)); t(nchar(d)); t(is.list(d)); t(lengths(d)); t(sapply(d, class)); t(lapply(d[1:2], function(e) hours(e))); t(for (e in d[1:2]) print(e)); t(dim(d)); t(nrow(data.frame(d=d))); t(data.frame(d=d, stringsAsFactors=TRUE)$d); t(cbind(data.frame(d=d), k=1)); t(data.frame(k=1:5, d)); t(I(d)); t(tibble::tibble(d=d)[2,]$d); t(order(d, decreasing=TRUE)); t(d[order(d, na.last=NA)])
