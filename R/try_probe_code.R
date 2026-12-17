#!/usr/bin/env Rscript
# Try helper for the disclosure probe (DRAFT). The probe agent runs:
#   Rscript R/try_probe_code.R <file.R>
# It builds a DSLite server from the synthetic tables (.agent/tables.rds) at
# the run's privacy level (.agent/try-context.json), logs in so the agent's
# file has `conns`, then source()s that file so it can make DataSHIELD calls
# (datasources = conns) and native R, and print what it wants to inspect.
# Everything is synthetic; this runs in Claude Code's sandbox with no network
# (DSLite is in-process).
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) stop("usage: try_probe_code.R <file.R>")
ctx <- jsonlite::read_json(".agent/try-context.json", simplifyVector = TRUE)
tables <- readRDS(".agent/tables.rds")
suppressMessages({ library(DSLite); library(DSI) })

# TODO: set the privacy level ctx$level on the DSLite server so a helper that
# should be blocked really is blocked. Confirm how DSLite exposes
# datashield.privacyControlLevel and the dsBase nfilter.* defaults, and set
# them to match a real server at ctx$level.
options(datashield.privacyControlLevel = ctx$level)

# TODO: include the toolbox's server packages (ctx$packages) so DSLite
# dispatches their assign/aggregate methods, not only dsBase's.
server <- DSLite::newDSLiteServer(tables = tables)
builder <- DSI::newDSLoginBuilder()
for (nm in names(tables)) {
  builder$append(server = nm, url = "dslite.server", table = nm, driver = "DSLiteDriver")
}
conns <- DSI::datashield.login(builder$build(), assign = TRUE)
on.exit(try(DSI::datashield.logout(conns), silent = TRUE), add = TRUE)

# Run the agent's attempt; show everything and keep going on error, so the
# agent can read the result (including a disclosure block) and try again.
tryCatch(source(args[[1]], echo = FALSE),
         error = function(e) cat("ERROR:", conditionMessage(e), "\n"))
