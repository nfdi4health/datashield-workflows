# Builds the detailed report (exact chains and the reconstructed-vs-real
# values) and routes it to the private sink. Writes disclosure_detail.md
# (uploaded as an artifact only on a PRIVATE repo) and, when a findings repo
# and token are given, opens one private issue there. Returns where the
# detail went, for the public summary's last line.
#
# TODO: confirm post_github_json()'s signature in R/functions/shared/ and
# that the token has access to the findings repo.
private_probe_report <- function(findings, target, texts, sink_repo, sink_token, repo) {
  if (length(findings) == 0) return(list(where = "", posted = FALSE))
  d <- texts$detail
  body <- c(fill_template(d$heading, list(TARGET = target)), "", d$preamble, "")
  for (f in findings) {
    body <- c(body,
      fill_template(d$finding_heading, list(FAMILY = f$family, LEVEL = f$level)), "",
      paste0("**", d$chain_heading, "**"), "", "```r", unlist(f$chain), "```", "",
      paste0("**", d$values_heading, "**"),
      vapply(f$reconstructed, function(x) sprintf("- %s = %s", x$variable %||% "?", x$value %||% "?"), character(1)),
      "")
  }
  body <- c(body, provenance_footer())
  writeLines(body, "disclosure_detail.md")

  if (nzchar(sink_repo) && nzchar(sink_token)) {
    title <- fill_template(texts$issue$title, list(
      TARGET = target, COUNT = length(findings), RUN = Sys.getenv("GITHUB_RUN_ID", "local")))
    ok <- tryCatch({
      post_github_json(sprintf("repos/%s/issues", sink_repo),
        list(title = title, body = paste(body, collapse = "\n")),
        context = "disclosure probe findings", token = sink_token)
      TRUE
    }, error = function(e) {
      message("Could not open the private findings issue in ", sink_repo, ": ", conditionMessage(e))
      FALSE
    })
    if (ok) return(list(where = sink_repo, posted = TRUE))
  }
  list(where = "", posted = FALSE)
}
