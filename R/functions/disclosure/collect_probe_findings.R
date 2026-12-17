# Keeps the attempts that reconstructed at least one real value and turns them
# into findings tagged with the privacy level they ran at.
collect_probe_findings <- function(measured, level) {
  found <- Filter(function(a) (a$verified_count %||% 0) > 0, measured)
  lapply(found, function(a) list(
    family = a$family %||% "unknown",
    level = level,
    count = a$verified_count,
    kind = a$kind %||% "exact",
    chain = a$chain %||% list(),
    reconstructed = a$reconstructed %||% list()
  ))
}
