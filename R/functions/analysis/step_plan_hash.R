# Hash of what a step was generated from, as the analyst wrote it: the
# step's own plan entry plus the plan's core (symbol, studies, variables).
# A step is regenerated when this changes and its files are untouched.
# The `kind` read_analysis_plan() derives from the settings is left out,
# so changing the type aliases in the settings doesn't rewrite every step.
step_plan_hash <- function(plan, step) {
  # Trailing whitespace of texts doesn't count: a folded text (`>`) at the
  # very end of the plan has no newline until a line is appended after it
  # (the bot's planned-packages line), which would change the hash.
  trim <- function(x) {
    if (is.list(x)) {
      x[] <- lapply(x, trim)
      x
    } else if (is.character(x)) {
      sub("\\s+$", "", x)
    } else {
      x
    }
  }
  plan <- trim(plan)
  step <- trim(step)
  variables <- lapply(plan$variables, function(v) v[setdiff(names(v), "kind")])
  # expand_plan_studies()'s bookkeeping isn't the analyst's: a study's
  # packages read the same whether declared once or per study.
  studies <- lapply(plan$studies, function(s) if (is.list(s)) s[setdiff(names(s), c("own_packages", "expanded"))] else s)
  text_hash(yaml::as.yaml(list(core = list(symbol = plan$symbol, studies = studies, variables = variables), step = step)))
}
