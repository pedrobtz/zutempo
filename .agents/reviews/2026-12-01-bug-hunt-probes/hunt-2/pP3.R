source("common.R")
for (RD in c(file.path(R.home("share"), "zoneinfo"), "/usr/share/zoneinfo")) { options(zutempo.tzdir = RD); zutempo_tz_reset()
ids <- zutempo:::ztp_tz_index(RD)$id; md <- tools::md5sum(file.path(RD, ids)); lk <- .Call(zutempo:::C_ztp_r_tz_link_target, ids); prim <- ifelse(is.na(lk), ids, lk)
cat(RD, "\n"); for (g in split(seq_along(ids), md)) if (length(unique(prim[g])) > 1) cat("  same bytes, not equal in zutempo:", paste(sprintf("%s(%s)", ids[g], prim[g]), collapse = "  "), "\n")
for (g in split(seq_along(ids), prim)) if (length(unique(md[g])) > 1) cat("  equal in zutempo, different bytes:", paste(ids[g], collapse = " "), "\n") }
