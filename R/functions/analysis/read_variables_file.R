# The project's variables, from its variables file (`path`, settings
# paths$variables): written by dsAnalysis's initVariables() from the
# servers, or by hand in the same format. The only source of variables:
# the plan has no variables section (a plan's `variables:` is ignored,
# read_analysis_plan()); roles belong in the plan's steps (outcome,
# exposure, adjust). Entries that would fail the plan check (`check`, a
# function of one entry returning its problems) are left out, not fatal: a
# variable with one category or no range (disclosure control) shouldn't stop
# the run. `kind` is derived from the type (`variable_types`). Returns
# list(variables, left_out, from_file): the variables, the names left out,
# and whether a file was read.
read_variables_file <- function(path, variable_types, check) {
  if (!nzchar(path) || !file.exists(path)) {
    return(list(variables = list(), left_out = character(0), from_file = FALSE))
  }
  from_file <- yaml::read_yaml(path)$variables
  name_of <- function(v) if (is.list(v) && is.character(v$name)) v$name else NA_character_
  kept <- list()
  left_out <- character(0)
  for (v in from_file) {
    if (is.list(v) && is.character(v$type) && !is.null(variable_types[[v$type]])) {
      v$kind <- variable_types[[v$type]]
    }
    if (length(check(v)) > 0) {
      left_out <- c(left_out, name_of(v))
      next
    }
    kept[[length(kept) + 1]] <- v
  }
  list(variables = kept, left_out = left_out[!is.na(left_out)], from_file = TRUE)
}
