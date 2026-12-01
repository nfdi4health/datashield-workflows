# The commit of datashield-workflows this run uses and the release it is
# or builds on ("v1.2.3", "v1.2.3 + 4 commits", "" before the first
# release), from `.commit` and `.version` in the shared files (written by
# the shared-files action, release-version.sh). `label` is what a reader
# sees: "v1.2.3 (3538f52)", or the short commit alone; "local" outside a
# workflow run.
workflow_release <- function(root = getOption("bot.shared_root", ".shared-workflows")) {
  first_line <- function(file) if (file.exists(file)) trimws(readLines(file, warn = FALSE)[1] %||% "") else ""
  commit <- first_line(file.path(root, ".commit"))
  version <- first_line(file.path(root, ".version"))
  if (is.na(commit) || !nzchar(commit)) commit <- "local"
  if (is.na(version)) version <- ""
  short <- substr(commit, 1, 7)
  list(commit = commit, version = version,
       label = if (nzchar(version)) sprintf("%s (%s)", version, short) else short)
}
