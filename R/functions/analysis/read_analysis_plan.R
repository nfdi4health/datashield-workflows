# Reads the analyst's plan file (YAML) and checks its fixed core with
# validate_analysis_plan(). Stops with every problem at once (wording from
# `texts$plan`), before any package install or Claude call, so the analyst
# can fix the file in one go. Packages may be declared once for all
# studies (expand_plan_studies()). Fills in defaults: symbol "D" (as in the
# dsAnalysis login templates), a step id from the title where none is
# given. The variables come only from `variables_file` (settings
# paths$variables: dsAnalysis's initVariables() writes it, or the analyst by
# hand; read_variables_file(), which derives each variable's `kind` from its
# type via `variable_types`); entries that wouldn't pass the check are left
# out and listed in `variables_left_out`. A plan's own `variables:` section
# is ignored (user, 2026-12-01: a plan with hundreds of variables is
# unreadable; roles belong in the steps): its number of entries is kept in
# `variables_ignored` for a note.
read_analysis_plan <- function(path, variable_types, texts, variables_file = "") {
  fail <- function(key, ...) stop(fill_template(texts$plan[[key]], list(PATH = path, ...)), call. = FALSE)
  if (!file.exists(path)) {
    fail("not_found")
  }
  plan <- tryCatch(yaml::read_yaml(path), error = function(e) fail("not_yaml", ERROR = conditionMessage(e)))
  if (!is.list(plan)) {
    fail("not_mapping")
  }

  if (is.null(plan$symbol)) {
    plan$symbol <- "D"
  }
  # Packages declared once for all studies (top-level `packages`).
  plan <- expand_plan_studies(plan)
  plan$steps <- lapply(plan$steps, function(s) {
    if (is.list(s) && is.null(s$id) && is.character(s$title)) {
      s$id <- step_id_from_title(s$title)
    }
    s
  })
  # The variables file is the only source of variables.
  plan$variables_ignored <- length(plan$variables)
  check <- function(v) check_plan_variable(v, fill_template(texts$plan$label_variable, list(NAME = v$name)), names(variable_types), texts)
  from_file <- read_variables_file(variables_file, variable_types, check)
  plan$variables <- from_file$variables
  plan$variables_left_out <- from_file$left_out
  plan$variables_from_file <- from_file$from_file

  problems <- validate_analysis_plan(plan, names(variable_types), texts)
  if (length(problems) > 0) {
    # A problem in the shared packages shows once, not once per study.
    problems <- unique(problems)
    stop(paste(c(fill_template(texts$plan$problems, list(PATH = path, COUNT = length(problems))), paste("-", problems)), collapse = "\n"), call. = FALSE)
  }
  plan
}
