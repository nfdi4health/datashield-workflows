# The DataSHIELD packages the studies don't have yet, as prompt text, in
# two lists: those whose catalogue status is in `statuses` (the plan's or
# the settings' package-status), which may be suggested, and all others
# (e.g. development or retired ones), which are only named so that a
# method one of them offers isn't counted as missing (user, 2026-12-01:
# missing means no known DataSHIELD package at all offers it). One line
# per server-side package, not installed, with its status and description,
# followed by its client package's functions from the function catalogue
# (`functions`, read_function_catalogue()) with their titles. Notes name
# the server package (the one the study servers need); its client is the
# name + `client_suffix`. Packages only in the function catalogue count as
# status "unknown".
# Returns list(text, names, functions, suggested): `names` and `functions`
# are the enums for other_package notes (both lists); `suggested` the
# names of the first list.
format_catalogue_for_prompt <- function(catalogue, functions, installed, client_suffix, statuses) {
  status_of <- function(n) {
    catalogue[[n]]$status %||% "unknown"
  }
  from_functions <- sub(paste0(client_suffix, "$"), "", unique(functions$package[endsWith(functions$package, client_suffix)]))
  keep <- unique(c(names(catalogue), from_functions))
  keep <- setdiff(keep[!endsWith(keep, client_suffix)], installed)
  if (length(keep) == 0) {
    return(list(text = "(none)", names = character(0), functions = character(0), suggested = character(0)))
  }
  suggested <- keep[vapply(keep, status_of, character(1)) %in% statuses]
  others <- setdiff(keep, suggested)

  offered <- functions[functions$package %in% paste0(keep, client_suffix), ]
  entries <- function(packages) {
    if (length(packages) == 0) {
      return("(none)")
    }
    unlist(lapply(sort(packages), function(n) {
      description <- catalogue[[n]]$description %||% ""
      own <- offered[offered$package == paste0(n, client_suffix), ]
      entry <- sprintf("- %s [%s]: %s", n, status_of(n), description)
      if (nrow(own) > 0) {
        entry <- c(entry, sprintf("    - %s()%s", own$function_name, ifelse(nzchar(own$title), paste0(": ", own$title), "")))
      }
      entry
    }))
  }
  text <- c(
    "May be suggested (the plan's package-status):", "", entries(suggested), "",
    "Not to be suggested, but they count: a method one of these offers is not missing; name the package all the same (its status is reported):", "",
    entries(others)
  )
  list(text = paste(text, collapse = "\n"), names = keep, functions = sort(unique(offered$function_name)), suggested = suggested)
}
