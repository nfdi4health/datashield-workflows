# Whether a step's scripts (`own`, its rows of find_bot_step_files()) no
# longer fit the planned packages. A step also counts as changed when the planned packages (`planned`,
# server package names, planned_packages()) no longer match its scripts: a
# package it could use is planned now, or one it needs is no longer.
step_packages_changed <- function(own, planned) {
  split <- function(x) unique(trimws(unlist(strsplit(x[nzchar(x)], ",", fixed = TRUE))))
  needs <- split(own$needs %||% "")
  possible <- split(own$possible %||% "")
  length(intersect(possible, planned)) > 0 || length(setdiff(needs, planned)) > 0
}

