# Whether the project removes the bot's branch once its pull request is
# closed: one of its workflow files (`dir`) calls
# cleanup-suggestion-branch.yml, as the caller that dsAnalysis's
# initProject() adds does. Commented-out lines don't count. The report then
# says what merging or closing the pull request does to the branch.
has_branch_cleanup <- function(dir = ".github/workflows") {
  files <- list.files(dir, pattern = "\\.ya?ml$", full.names = TRUE)
  any(vapply(files, function(f) {
    lines <- sub("#.*$", "", readLines(f, warn = FALSE))
    any(grepl("uses:.*cleanup-suggestion-branch\\.ya?ml", lines))
  }, logical(1)))
}
