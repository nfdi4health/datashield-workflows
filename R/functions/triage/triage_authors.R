# The logins whose marker comments count as a triage (is_triage_comment()):
# TRIAGE_AUTHORS, exact logins separated by commas or spaces; empty means
# github-actions[bot], the author of triage on the API.
triage_authors <- function(value = Sys.getenv("TRIAGE_AUTHORS")) {
  authors <- strsplit(trimws(value), "[,[:space:]]+")[[1]]
  authors <- authors[nzchar(authors)]
  if (length(authors) == 0) "github-actions[bot]" else authors
}
