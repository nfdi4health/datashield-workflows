# What drafted a script, for its header line (texts$script$header,
# {{DRAFTED_WITH}}): the release of datashield-workflows, the dsAnalysis
# used (`dsanalysis`, from record_dsanalysis_version()) and the Claude
# model, e.g. "datashield-workflows v1.2.3 (3538f52), dsAnalysis 1.0.0
# (a1b2c3d), claude-opus-5". Stays in the script after the merge, when the
# pull request's footer is out of sight.
drafted_with <- function(dsanalysis, model) {
  parts <- c(sprintf("datashield-workflows %s", workflow_release()$label),
             if (nzchar(dsanalysis %||% "")) sprintf("dsAnalysis %s", dsanalysis),
             if (nzchar(model %||% "")) model)
  paste(parts, collapse = ", ")
}
