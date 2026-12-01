# Notes which dsAnalysis the analysis bot used (its functions update the
# project's DSLite setup and mock data): the version in its DESCRIPTION
# and the commit checked out (dsanalysis-ref, default main, which alone
# says little later). Recorded for the report's provenance line
# (record_provenance(), kind "tool") and returned for the scripts' header,
# e.g. "1.0.0 (a1b2c3d)"; "" when `dir` holds no dsAnalysis.
record_dsanalysis_version <- function(dir) {
  desc <- file.path(dir, "DESCRIPTION")
  if (!file.exists(desc)) {
    return("")
  }
  version <- unname(read.dcf(desc, fields = "Version")[1, 1])
  commit <- suppressWarnings(tryCatch(
    system2("git", c("-C", dir, "rev-parse", "--short=7", "HEAD"), stdout = TRUE, stderr = FALSE),
    error = function(e) character(0)
  ))
  commit <- if (length(commit) == 1 && grepl("^[0-9a-f]{7}$", commit)) commit else ""
  label <- if (nzchar(commit)) sprintf("%s (%s)", version, commit) else version
  record_provenance("tool", "dsAnalysis", label)
  label
}
