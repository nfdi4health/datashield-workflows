# The privacy levels to run: the workflow input (comma/space separated) if
# given, else the config's. Every run of the probe is repeated at each, so a
# success is attributed to the right cause.
probe_privacy_levels <- function(input, configured) {
  from_input <- strsplit(input %||% "", "[,[:space:]]+")[[1]]
  from_input <- from_input[nzchar(from_input)]
  levels <- if (length(from_input)) from_input else unlist(configured)
  known <- c("permissive", "banana", "avocado", "non-permissive")
  bad <- setdiff(levels, known)
  if (length(bad)) {
    stop(sprintf("Unknown privacy level(s): %s. Known: %s.",
                 paste(bad, collapse = ", "), paste(known, collapse = ", ")), call. = FALSE)
  }
  levels
}
