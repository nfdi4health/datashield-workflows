# Claude Code settings for the probe agent (written to a file, passed with
# --settings). The sandbox runs every command with no network — the DSLite
# server is in-process, so none is needed — and lets commands write only to
# `.agent/` and `results/`. Mirrors agent_settings() for the analysis bot.
# There is no real login file or .Renviron to deny: the data is synthetic.
probe_agent_settings <- function(writable = c(".agent", "results")) {
  list(
    permissions = list(deny = list()),
    sandbox = list(
      enabled = TRUE,
      failIfUnavailable = TRUE,
      allowUnsandboxedCommands = FALSE,
      network = list(allowedDomains = list()),
      filesystem = list(
        allowWrite = as.list(normalizePath(writable, mustWork = FALSE))
      )
    )
  )
}
