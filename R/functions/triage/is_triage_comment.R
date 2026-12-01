# Whether a comment is a triage: the marker of format_triage_comment() at
# its start, written by one of the triage authors. Only they count, as in
# the gate (.github/actions/issue-triage-gate): anyone can copy the marker.
# The authors are github-actions[bot] (triage on the API, GITHUB_TOKEN) and,
# with triage in the runner, the App that posts there (`<slug>[bot]`):
# TRIAGE_AUTHORS, exact logins separated by commas or spaces.
is_triage_comment <- function(x, authors = triage_authors()) {
  isTRUE((x$user$login %||% "") %in% authors) && grepl("^<!-- bot-triage: [a-z-]+ -->", x$body %||% "")
}
