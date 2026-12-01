# Opens an issue for possible bugs in the code that the roxygen review found
# in one file at an issue confidence (bug_issue_levels()), as the test bot
# does for failed tests (create_bug_issue()): one issue per file, more
# durable than the bot PR, which may be closed. An open issue with the same
# title only gets a comment naming the findings (post_issue_once()), and an
# identical comment isn't posted twice. `bugs` are this run's new entries
# of kind "bug" (merge_roxygen_findings()). Returns the issue's URL, or NULL.
create_roxygen_bug_issue <- function(path, bugs) {
  title <- sprintf("Possible bug found while reviewing the documentation: %s", path)
  details <- unlist(lapply(bugs, function(b) {
    c(sprintf("### %s (%s confidence)", b$summary, b$confidence), "", b$explanation, "")
  }))
  body <- c(
    sprintf("While reviewing the documentation of `%s`, the roxygen suggestion workflow noticed what looks like a bug in the code. Nothing in the code was changed; please check.", path),
    "",
    details
  )
  comment <- c(
    "Found again in a later review:",
    "",
    vapply(bugs, function(b) sprintf("- %s", b$summary), character(1))
  )
  post_issue_once(title, paste(body, collapse = "\n"), sprintf("possible code bugs (%s)", path),
    comment = paste(comment, collapse = "\n"))
}
