# Gives every study of a plan its full package list, so the analyst
# declares the server packages once (user, 2026-12-01): a top-level
# `packages: {dsBase: "6.3.5"}` applies to all studies; a study's own
# `packages` adds to it or overrides a version for that study only. A
# study may also be just its server name (`studies: [study1, study2]`).
# Returns the plan with `studies` as list(server, packages) entries; the
# checks (validate_analysis_plan()) run on the result.
expand_plan_studies <- function(plan) {
  shared <- plan$packages
  if (!is.list(shared)) {
    shared <- list()
  }
  plan$studies <- lapply(plan$studies, function(s) {
    if (is.character(s) && length(s) == 1) {
      s <- list(server = s)
    }
    if (!is.list(s)) {
      return(s)
    }
    own <- s$packages
    s$own_packages <- own  # checked on its own; the shared ones once, under `packages`
    s$expanded <- TRUE
    if (length(shared) > 0 && (is.null(own) || is.list(own))) {
      merged <- shared
      for (p in names(own)) {
        merged[[p]] <- own[[p]]
      }
      s$packages <- merged
    }
    s
  })
  plan
}
