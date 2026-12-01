# The package checkboxes of the analysis bot's pull request description
# (format_analysis_report()): lines like
#   - [x] ... <!-- bot-suggest-package: dsTidyverse -->
# Returns list(ticked, unticked), package names. `body` may be NULL or
# empty (no open pull request): both empty.
read_package_boxes <- function(body) {
  lines <- strsplit(body %||% "", "\n", fixed = TRUE)[[1]]
  pattern <- "^\\s*[-*]\\s+\\[([ xX])\\].*<!-- bot-suggest-package: ([A-Za-z0-9._]+) -->"
  hits <- lines[grepl(pattern, lines)]
  state <- sub(pattern, "\\1", hits)
  name <- sub(pattern, "\\2", hits)
  list(ticked = unique(name[state %in% c("x", "X")]), unticked = unique(name[state == " "]))
}
