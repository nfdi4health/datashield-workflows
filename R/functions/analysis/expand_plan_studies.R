# Gives every study of a plan its full package list, so the analyst
# declares the server packages once (user, 2026-12-01):
#   studies: [study1, study2, study3]
#   packages: {dsBase: "6.3.5"}                  # all studies
#   study-specific-packages:                     # only where a study differs
#     study3: {dsBase: "6.3.2", dsMediation: "0.1.0"}
# A study's specific packages add to the shared ones or override a version
# for that study only. The older form, a study entry with its own
# `packages` (`- server: study3` + `packages:`), is still read the same way.
# Returns the plan with `studies` as list(server, packages) entries; the
# checks (validate_analysis_plan()) run on the result.
expand_plan_studies <- function(plan) {
  shared <- plan$packages
  if (!is.list(shared)) {
    shared <- list()
  }
  specific <- plan$`study-specific-packages`
  if (!is.list(specific)) {
    specific <- list()
  }
  plan$studies <- lapply(plan$studies, function(s) {
    if (is.character(s) && length(s) == 1) {
      s <- list(server = s)
    }
    if (!is.list(s)) {
      return(s)
    }
    own <- s$packages
    if (is.character(s$server) && is.list(specific[[s$server]])) {
      own <- c(own[setdiff(names(own), names(specific[[s$server]]))], specific[[s$server]])
    }
    s$own_packages <- own  # checked on its own; the shared ones once, under `packages`
    s$expanded <- TRUE
    if (is.null(own) || is.list(own)) {
      merged <- shared
      for (p in names(own)) {
        merged[[p]] <- own[[p]]
      }
      s$packages <- if (length(merged) > 0) merged else own
    }
    s
  })
  plan
}
