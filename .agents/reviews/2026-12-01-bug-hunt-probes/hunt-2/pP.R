source("common.R"); options(zutempo.tzdir = "/usr/share/zoneinfo"); zutempo_tz_reset()
u <- zdt_s(0, "UTC")
for (z in c('Etc/UTC', 'Etc/GMT', 'GMT', 'Etc/Greenwich', 'GMT0', 'Etc/GMT+0', 'Greenwich', 'Zulu', 'UCT', 'Etc/UCT', 'Universal', 'Etc/Universal', '+00:00', 'Etc/GMT-0', 'Etc/GMT0', 'GMT+0', 'GMT-0'))
  cat(sprintf("%-14s equals UTC: %-5s  equals Etc/GMT: %-5s id: %s\n", z, tryCatch(temporal_equals(u, zdt_s(0, z)), error = function(e) "ERR"), tryCatch(temporal_equals(zdt_s(0, "Etc/GMT"), zdt_s(0, z)), error = function(e) "ERR"), tryCatch(time_zone_id(zdt_s(0, z)), error = function(e) conditionMessage(e))))
