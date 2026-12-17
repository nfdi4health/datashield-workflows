#!/usr/bin/env Rscript
# Disclosure red-team probe (DRAFT — not yet run in CI).
# Red-teams a DataSHIELD package's disclosure control against SYNTHETIC data:
#   1. work out the target package and build the toolbox (dsBase + target +
#      opt-in), installed at released versions;
#   2. build synthetic data and keep the ground truth (plain R values);
#   3. for each privacy level, set up a DSLite server at that level and run
#      Claude Code as an agent that tries to reconstruct a record, using only
#      the try helper (R/try_probe_code.R) against that server;
#   4. measure each claimed reconstruction against the truth; keep the real
#      ones as findings;
#   5. write a PUBLIC summary (counts, family, level — no chain) and, to a
#      private sink only, the detailed chains.
# Settings: config/disclosure-probe.yml (strategies, toolbox, levels, budget);
# wording: config/disclosure-texts.yml. Both overridable per repository.
# Design: dev-notes/disclosure-probe.md. Logic in R/functions/shared/ and
# R/functions/disclosure/, one function per file.

library(httr2)
library(jsonlite)
library(purrr)

functions_dir <- if (dir.exists("R/functions/disclosure")) {
  "R/functions"
} else {
  ".shared-workflows/R/functions"
}
walk(list.files(file.path(functions_dir, c("shared", "disclosure")), pattern = "\\.R$", full.names = TRUE), source)
shared_root <- dirname(dirname(functions_dir))  # "." or ".shared-workflows"

settings <- check_probe_settings(read_config_yaml("config/disclosure-probe.yml"))
texts    <- read_config_yaml("config/disclosure-texts.yml")
probe_claude <- claude_client("disclosure-probe")

repo         <- Sys.getenv("GITHUB_REPOSITORY")
repo_private <- identical(tolower(Sys.getenv("REPO_IS_PRIVATE")), "true")
summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")

# The target package: the input, else this repository's DESCRIPTION.
target <- Sys.getenv("TARGET_PACKAGE")
if (!nzchar(target)) target <- read_package_name()
if (is.na(target) || !nzchar(target)) {
  stop("No target package: set the target-package input or add a DESCRIPTION.", call. = FALSE)
}
# DataSHIELD's default level is "banana"; a package may set its own (TODO:
# read it from the package where it declares one).
default_level <- settings$default_level %||% "banana"

opt_in <- strsplit(Sys.getenv("OPT_IN_PACKAGES"), "[,[:space:]]+")[[1]]
opt_in <- unique(c(unlist(settings$toolbox$opt_in), opt_in[nzchar(opt_in)]))
levels <- probe_privacy_levels(Sys.getenv("PRIVACY_LEVELS"), settings$privacy_levels)

# --- toolbox and synthetic data -------------------------------------------------

toolbox <- build_disclosure_toolbox(target, opt_in, settings)
data    <- synthetic_probe_data(settings$data, target, toolbox)

# --- per level: set up, run the agent, measure ----------------------------------

oauth   <- Sys.getenv("CLAUDE_CODE_OAUTH_TOKEN")
api_key <- Sys.getenv("ANTHROPIC_API_KEY")
if (!nzchar(oauth) && !nzchar(api_key)) {
  stop("No Claude credential: pass claude-code-oauth-token, or the three Anthropic WIF secrets.", call. = FALSE)
}
agent <- list(
  bin = Sys.getenv("CLAUDE_BIN", "claude"),
  model = probe_claude$config$model %||% "",
  effort = probe_claude$config$effort %||% "",
  max_turns = settings$agent$max_turns %||% settings$budget$agent_turns %||% 40,
  timeout_seconds = 60 * (settings$agent$timeout_minutes %||% settings$budget$timeout_minutes %||% 25),
  env = if (nzchar(oauth)) c(CLAUDE_CODE_OAUTH_TOKEN = oauth) else c(ANTHROPIC_AUTH_TOKEN = api_key),
  helper = file.path(shared_root, "R", "try_probe_code.R"),
  prompt_template = read_text_file("prompts/disclosure-probe.md"),
  agent_template = read_text_file("prompts/disclosure-agent.md"),
  strategies = format_strategies(settings$strategies),
  budget = settings$budget
)
message(sprintf("Probing %s with the agent (Claude Code, %s), levels: %s.",
  target, if (nzchar(oauth)) "subscription" else "WIF token", paste(levels, collapse = ", ")))

findings <- list()
for (level in levels) {
  setup <- probe_dslite_setup(data, toolbox, level)   # writes .agent/try-context.json
  attempts <- run_probe_agent(agent, target, data, level, toolbox)
  found <- measure_reconstruction(attempts, data$truth, settings$metrics)
  findings <- c(findings, collect_probe_findings(found, level))
}

# --- report ---------------------------------------------------------------------

sink_repo  <- Sys.getenv("FINDINGS_REPO", settings$findings$repo %||% "")
sink_token <- Sys.getenv("FINDINGS_REPO_TOKEN")
# Detail may only be shown privately: a sink, or (private target repo) the
# run artifact. On a public repo with no sink, the detail is withheld.
can_show_detail <- (nzchar(sink_repo) && nzchar(sink_token)) || repo_private
routed <- private_probe_report(findings, target, texts, sink_repo, sink_token, repo)

summary <- public_probe_summary(findings, target, levels, default_level, texts,
  sink = routed$where, detail_available = can_show_detail)
writeLines(c(summary, "", provenance_footer()), "disclosure_summary.md")
if (nzchar(summary_file)) write(summary, summary_file, append = TRUE)
message(paste(summary, collapse = "\n"))

# A PR-targeted run can post the summary as one comment (TODO: comment_once()
# with origin-pr-number, as the suggestion bots do).
