# Logs what a Claude Code call used, like log_claude_usage() does for the
# API: turns and tokens (on a subscription the cost isn't billed per call;
# Claude Code's estimate is shown when it gives one). Tool calls the
# permission rules refused are listed too (`permission_denials`), so a run
# shows when, e.g., the analysis agent couldn't run its try helper.
log_claude_code_usage <- function(result, label) {
  u <- result$usage %||% list()
  message(sprintf("Claude Code usage (%s): %s turn(s), input %s, cache read %s, output %s tokens%s", label,
    result$num_turns %||% "?", u$input_tokens %||% "?", u$cache_read_input_tokens %||% 0, u$output_tokens %||% "?",
    if (!is.null(result$total_cost_usd)) sprintf(", about %.2f USD if it were billed", result$total_cost_usd) else ""))
  denials <- result$permission_denials %||% list()
  if (length(denials) > 0) {
    tools <- vapply(denials, function(d) as.character(d$tool_name %||% "?"), character(1))
    message(sprintf("Claude Code (%s): %d tool call(s) refused by the permission rules: %s", label, length(denials),
      paste(sprintf("%s (%d)", names(table(tools)), as.integer(table(tools))), collapse = ", ")))
    # The refused commands themselves (Bash), shortened, to see which rule
    # was too narrow.
    commands <- unlist(lapply(denials, function(d) d$tool_input$command))
    for (cmd in utils::head(unique(commands), 5)) {
      message(sprintf("  refused: %s", substr(gsub("\\s+", " ", cmd), 1, 200)))
    }
  }
}
