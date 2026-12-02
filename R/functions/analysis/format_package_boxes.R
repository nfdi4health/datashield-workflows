# The report's section on packages the studies don't have yet, with one
# checkbox per package (read back by read_package_boxes()): ticked for the
# planned ones (`r$planned`, planned_packages(): the steps were drafted
# with them, the scripts that use them are listed, and a request for the
# data owners follows), empty for the suggested ones of this run's
# other_package notes (`other`, each with its step_title), grouped by
# package, those used by the most steps first, at most
# `r$max_package_boxes` with a box; the rest are listed without one.
# Unticking a planned box drafts its steps without the package again.
# A suggested package's line names its steps; what it would do in each is
# collapsed below the line (<details>). The box and its marker stay on one
# line: read_package_boxes() and the workflow's `boxes` job read that line.
# `r$box_wait_minutes` (the workflow's box-wait-minutes) adds the sentence
# on the wait before a box run to the intro.
# `t` is texts$report. Returns the lines (character(0) if nothing to say).
format_package_boxes <- function(other, r, t) {
  planned <- r$planned %||% character(0)
  if (length(other) == 0 && length(planned) == 0) {
    return(character(0))
  }
  marker <- function(p) sprintf("<!-- bot-suggest-package: %s -->", p)
  status <- function(p) r$package_status[[p]] %||% "unknown"
  intro <- fill_template(t$packages_intro, r$names)
  wait <- suppressWarnings(as.numeric(r$box_wait_minutes %||% 0))
  if (!is.na(wait) && wait > 0) {
    intro <- paste(intro, fill_template(t$packages_wait, list(MINUTES = format(wait))))
  }
  out <- c("", t$packages_heading, "", intro, "")

  # Planned: the version tested with, from "client v (server: name v)".
  tested <- strsplit(r$planned_versions %||% "", ", ", fixed = TRUE)[[1]]
  server_version <- function(p) {
    hit <- regmatches(tested, regexpr(sprintf("server: %s [^)]+", p), tested))
    if (length(hit) == 0) "" else sub(sprintf("^server: %s ", p), "", hit[1])
  }
  needs <- r$needs %||% data.frame(step = character(0), needs = character(0))
  steps_using <- function(p) {
    hits <- needs$step[vapply(strsplit(needs$needs, ",\\s*"), function(x) p %in% x, logical(1))]
    unique(hits)
  }
  for (p in names(planned)) {
    used <- steps_using(p)
    where <- if (length(used) > 0) {
      fill_template(t$package_used_in, list(STEPS = paste(sprintf("`%s`", used), collapse = ", ")))
    } else {
      t$package_not_used
    }
    version <- server_version(p)
    out <- c(out, sprintf("- [x] **%s** (%s%s): %s %s", p, t$package_planned,
      if (nzchar(version)) paste0(", ", fill_template(t$package_tested_version, list(VERSION = version))) else "", where, marker(p)))
  }

  # Suggested: grouped by package, the most steps first.
  other <- Filter(function(n) !n$package %in% names(planned), other)
  if (length(other) > 0) {
    packages <- unique(vapply(other, function(n) n$package, character(1)))
    n_steps <- vapply(packages, function(p) length(unique(vapply(Filter(function(n) identical(n$package, p), other), function(n) n$step_title, character(1)))), integer(1))
    packages <- packages[order(-n_steps, packages)]
    for (i in seq_along(packages)) {
      p <- packages[i]
      mine <- Filter(function(n) identical(n$package, p), other)
      # The line names the steps; what the package would do in each is
      # collapsed below it (indented, so it belongs to the list item).
      titles <- unique(vapply(mine, function(n) n$step_title, character(1)))
      details <- vapply(mine, function(n) {
        fn <- if (nzchar(n[["function"]] %||% "")) sprintf(" (`%s()`)", n[["function"]]) else ""
        sprintf("  - *%s*%s: %s", n$step_title, fn, n$text)
      }, character(1))
      box <- if (i <= (r$max_package_boxes %||% 3)) "- [ ] " else "- "
      line <- sprintf("%s**%s** (%s): %s", box, p, status(p),
        fill_template(t$package_for_steps, list(STEPS = paste(sprintf("*%s*", titles), collapse = ", "))))
      if (startsWith(box, "- [")) {
        line <- paste(line, marker(p))
      }
      out <- c(out, line, "", sprintf("  <details><summary>%s</summary>", t$package_details), "", details, "", "  </details>", "")
    }
  }

  # The request for the data owners, ready to forward.
  used_planned <- Filter(function(p) length(steps_using(p)) > 0, names(planned))
  if (length(used_planned) > 0) {
    list_packages <- paste(vapply(used_planned, function(p) {
      v <- server_version(p)
      if (nzchar(v)) sprintf("%s (version %s)", p, v) else p
    }, character(1)), collapse = ", ")
    out <- c(out, "", t$request_heading, "", "```text",
      fill_template(t$request_text, list(PACKAGES = list_packages, STUDIES = paste(r$plan_servers %||% character(0), collapse = ", "))),
      "```")
  }
  out
}
