# Builds the PUBLIC summary: counts per (family, level) and a one-line
# severity, no chain and no values. A finding that needs only a level looser
# than "permissive" — i.e. reachable at the package's default or stricter — is
# the serious one and is listed first.
public_probe_summary <- function(findings, target, levels, default_level, texts, sink, detail_available) {
  r <- texts$report
  out <- c(r$summary_heading, "", fill_template(r$intro, list(TARGET = target)))
  if (length(findings) == 0) {
    return(c(out, "", fill_template(r$nothing_found, list(BUDGET = "the configured budget")), "", r$footer_note))
  }
  serious <- function(f) !identical(f$level, "permissive")
  findings <- findings[order(vapply(findings, function(f) if (serious(f)) 0L else 1L, integer(1)))]
  lines <- vapply(findings, function(f) {
    sev <- if (serious(f)) r$severity_default_or_stricter else r$severity_permissive_only
    metric <- if (identical(f$kind, "approximate")) "approximate" else "exact"
    fill_template(r$finding_line, list(FAMILY = f$family, LEVEL = f$level,
      COUNT = f$count, METRIC = metric, SEVERITY = sev))
  }, character(1))
  tail_line <- if (detail_available && nzchar(sink)) {
    fill_template(r$detail_routed, list(SINK = sink))
  } else {
    r$detail_withheld
  }
  c(out, "", lines, "", tail_line, "", r$footer_note)
}
