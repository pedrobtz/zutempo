.libPaths(c("/private/tmp/claude-501/-Users-pbtz-src-github-com-pedrobtz-zutempo/f1f2217e-667e-4755-acc3-210338471e72/scratchpad/hunt/lib", .libPaths()))
suppressPackageStartupMessages(library(zutempo))
t <- function(expr) { cat("> ", deparse(substitute(expr))[1], "\n"); tryCatch({r <- withVisible(expr); print(r$value)}, error=function(e) {cat("  ERR[", class(e)[1], "]: ", conditionMessage(e), "\n"); NULL}, warning=function(w){cat("  WARN: ", conditionMessage(w), "\n"); NULL}); invisible() }
