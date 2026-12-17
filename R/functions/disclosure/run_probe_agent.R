# Runs Claude Code as the probe agent for one privacy level and returns its
# attempts (parsed from the forced structured output). Mirrors
# ask_agent_for_scripts(): the only command the agent may run is the try
# helper; it runs in the sandbox (no network, writes only under .agent/),
# with only its own credential (others blanked). The agent's claims are NOT
# trusted here — measure_reconstruction() checks them against the truth.
run_probe_agent <- function(agent, target, data, level, toolbox) {
  dir <- ".agent"
  dir.create(dir, showWarnings = FALSE)
  dir.create(file.path(dir, "tmp"), showWarnings = FALSE)
  dir.create("results", showWarnings = FALSE)

  schema <- list(type = "object", properties = list(
    attempts = list(type = "array", items = list(type = "object", properties = list(
      family = list(type = "string", description = "the strategy key tried"),
      chain = list(type = "array", items = list(type = "string"),
                   description = "the ordered calls, enough to reproduce"),
      reconstructed = list(type = "array", items = list(type = "object", properties = list(
        variable = list(type = "string"), key = list(type = "string"),
        value = list(type = "number")), required = list("variable", "value"))),
      kind = list(type = "string", enum = list("exact", "approximate")),
      stopped_at = list(type = "string", description = "where a non-working chain was blocked")),
      required = list("family", "chain")))),
    required = list("attempts"))
  jsonlite::write_json(schema, file.path(dir, "schema.json"), auto_unbox = TRUE, null = "null")
  jsonlite::write_json(probe_agent_settings(), file.path(dir, "settings.json"), auto_unbox = TRUE, pretty = TRUE)

  variables <- paste(unique(unlist(lapply(data$tables, names))), collapse = ", ")
  b <- agent$budget
  budget_text <- sprintf("%s agent turns, %s minutes, up to %s try-helper calls",
    b$agent_turns %||% agent$max_turns, b$timeout_minutes %||% "the job timeout", b$max_try_calls %||% "a reasonable number")
  prompt <- fill_template(agent$prompt_template, list(
    TARGET = target, VARIABLES = variables,
    TOOLBOX = paste(toolbox$clients, collapse = ", "),
    LEVEL = level, BUDGET = budget_text, STRATEGIES = agent$strategies, HELPER = agent$helper))
  agent_part <- fill_template(agent$agent_template, list(
    HELPER = agent$helper, CONNECTIONS = "The connections cover the synthetic studies."))
  writeLines(c(prompt, "", agent_part), file.path(dir, "prompt.md"))

  args <- c("-p", claude_code_isolation_args(), "--output-format", "json", "--no-session-persistence",
    "--json-schema", paste(readLines(file.path(dir, "schema.json"), warn = FALSE), collapse = ""),
    "--settings", file.path(dir, "settings.json"),
    "--tools", "Read,Write,Edit,Glob,Grep,Bash",
    "--allowedTools", paste(c("Read,Glob,Grep", sprintf("Edit(./%s/**)", dir),
       sprintf("Bash(Rscript %s:*)", agent$helper)), collapse = ","),
    "--permission-mode", "dontAsk", "--max-turns", as.character(agent$max_turns))
  if (nzchar(agent$model %||% "")) args <- c(args, "--model", agent$model)
  if (nzchar(agent$effort %||% "")) args <- c(args, "--effort", agent$effort)

  blank_names <- setdiff(credential_variables(), names(agent$env))
  blank <- setNames(rep("", length(blank_names)), blank_names)
  r_env <- c(TMPDIR = normalizePath(file.path(dir, "tmp")),
             R_PROFILE_USER = file.path(normalizePath(dir), "no-profile"), RENV_ACTIVATE_PROJECT = "FALSE")
  env <- c(blank, agent$env, r_env, CLAUDE_CODE_SUBPROCESS_ENV_SCRUB = "1", "current")
  run <- processx::run(agent$bin, args, stdin = file.path(dir, "prompt.md"), env = env,
    timeout = agent$timeout_seconds, error_on_status = FALSE)
  if (isTRUE(run$timeout)) {
    message(sprintf("Probe agent took longer than %s seconds at level %s and was stopped.", agent$timeout_seconds, level))
    return(list())
  }
  if (nzchar(run$stderr)) message(substr(run$stderr, 1, 2000))
  result <- read_claude_code_result(run$stdout)
  log_claude_code_usage(result, paste("disclosure probe", level))
  result$structured_output$attempts %||% list()
}
