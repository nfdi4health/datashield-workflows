# The SYNTHETIC data the probe runs against, and the ground truth. The data
# is plain R, so every real value is known and a claimed reconstruction can
# be checked against it. Never real study data.
#
# DRAFT: only the CNSIM path is sketched.
# TODO:
#   - "cnsim": load DSLite's CNSIM tables (confirm the exact dataset names
#     and that they ship with DSLite / dsBase test data).
#   - "mock": load the target package's own test/mock data when it ships some.
#   - a path: read the .rda/.rds a maintainer provides.
#   - data$edge_cases: add rows with values just below each nfilter threshold
#     (shared with the implementer's "disclosure edge-case tests").
synthetic_probe_data <- function(data_cfg, target, toolbox) {
  source <- data_cfg$source %||% "cnsim"
  if (!identical(source, "cnsim")) {
    message("Data source '", source, "' not implemented in the draft; using cnsim.")
  }
  tables <- tryCatch({
    e <- new.env()
    utils::data(list = c("CNSIM1", "CNSIM2", "CNSIM3"), package = "DSLite", envir = e)
    list(study1 = e$CNSIM1, study2 = e$CNSIM2, study3 = e$CNSIM3)
  }, error = function(err) {
    message("Could not load CNSIM from DSLite: ", conditionMessage(err),
            " — set data.source or provide the tables.")
    list()
  })
  list(tables = tables, truth = tables)
}
