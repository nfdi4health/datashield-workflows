# Ends a bot PR's merged report (roxygen and tests): the report's lines
# (`body`), then `legacy` — the description of a bot PR from before this
# report format — collapsed, and the hidden state for the next run
# (encode_suggestion_state()), after the run's provenance
# (provenance_footer()). The visible part is cut, at a line end, to fit
# GitHub's 65536-character limit together with the hidden part, which is
# never cut. A state too large to keep is left out, with a note.
finish_suggestion_report <- function(body, state, legacy = NULL) {
  encoded <- encode_suggestion_state(state)
  hidden <- paste(c(provenance_footer(), encoded), collapse = "\n")
  body <- paste(body, collapse = "\n")
  if (!nzchar(encoded) && length(state$entries) > 0) {
    body <- paste0(body, "\n\n_This report is too large to keep its details in this description: ticking or unticking boxes here has no effect, and the next run reviews from scratch._")
  }
  room <- 62000 - nchar(hidden)
  if (!is.null(legacy)) {
    legacy <- substr(legacy, 1, max(0, min(20000, room - nchar(body) - 200)))
    if (nzchar(legacy)) {
      body <- paste0(body, "\n\n<details><summary>Earlier reports (before this report format)</summary>\n\n", legacy, "\n\n</details>")
    }
  }
  if (nchar(body) > room) {
    cut <- substr(body, 1, room - 100)
    cut <- sub("\n[^\n]*$", "", cut)
    body <- paste0(cut, "\n\n… truncated — see the job log for the rest.")
  }
  paste0(body, "\n\n", hidden)
}
