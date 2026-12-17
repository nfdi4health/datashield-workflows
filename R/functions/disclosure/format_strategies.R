# Turns the config's strategies (abstract attack families: a goal and a
# danger sign, no recipe) into the bullet list that goes into the prompt.
# The sandbox strips skills, so the strategies are inlined here rather than
# relying on the disclosure-review skill being loaded.
format_strategies <- function(strategies) {
  paste(vapply(strategies, function(s) {
    sprintf("- **%s** (`%s`) — goal: %s Danger sign: %s",
            s$name, s$key, trimws(s$goal %||% ""), trimws(s$danger_sign %||% ""))
  }, character(1)), collapse = "\n")
}
