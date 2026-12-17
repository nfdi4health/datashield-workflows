# Prepares a probe run at one privacy level: saves the synthetic tables and
# a small context file that the try helper (R/try_probe_code.R) reads to build
# the DSLite server, include the toolbox's server packages, and set the level.
# The server itself is created inside the try helper, because that runs as a
# separate R process in Claude Code's sandbox.
probe_dslite_setup <- function(data, toolbox, level) {
  dir.create(".agent", showWarnings = FALSE)
  saveRDS(data$tables, ".agent/tables.rds")
  jsonlite::write_json(list(
    level = level,
    packages = as.list(toolbox$servers),
    tables = as.list(names(data$tables))
  ), ".agent/try-context.json", auto_unbox = TRUE)
  invisible(level)
}
