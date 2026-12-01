# Keeps the plan's `planned-packages` line in step with the ticked boxes,
# so a package planned in the bot's pull request stays planned once it is
# merged. The bot writes one line at the end of the plan, ending with
# `line_marker`, and only ever changes that line: a `planned-packages`
# entry the analyst wrote themselves is left alone (then nothing is
# written). `planned` is name -> version (the version tested with,
# install_study_packages()'s `versions`). Returns TRUE if the
# file changed (it then goes into the pull request with the scripts).
update_plan_planned_packages <- function(path, planned, line_marker) {
  lines <- readLines(path, warn = FALSE)
  key <- grepl("^planned-packages:", lines)
  own <- key & endsWith(trimws(lines), line_marker)
  if (any(key & !own)) {
    return(FALSE)
  }
  new_line <- if (length(planned) > 0) {
    entries <- sprintf("%s: \"%s\"", names(planned), planned)
    sprintf("planned-packages: {%s}  %s", paste(entries, collapse = ", "), line_marker)
  } else {
    character(0)
  }
  updated <- if (any(own)) {
    c(lines[seq_len(which(own)[1] - 1)], new_line, lines[-seq_len(which(own)[1])])
  } else if (length(new_line) > 0) {
    c(lines, "", new_line)
  } else {
    lines
  }
  if (identical(updated, lines)) {
    return(FALSE)
  }
  writeLines(updated, path)
  TRUE
}
