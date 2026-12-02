#!/usr/bin/env Rscript
# Drafts DataSHIELD analysis scripts from the analyst's plan file
# (config/analysis-plan.yml in a dsAnalysis project) and tests them before
# anything is proposed:
#   1. read and check the plan's core (studies, variables, steps);
#   2. decide per step: new, changed (untouched files, plan changed),
#      unchanged, or edited by the analyst (never overwritten);
#   3. install the studies' server packages and matching clients;
#   4. write mock data from the plan and point the project's DSLite setup
#      at it (dsAnalysis's own functions);
#   5. one step at a time, in plan order: ask Claude for it, check every
#      DataSHIELD call and column against the installed clients and the
#      plan, run all scripts in testing mode, repair rounds if it fails;
#      steps depending on a failed one (depends_on, else all earlier
#      steps) wait for the next run;
#   6. keep the passing scripts, write the main.R and dependencies.R
#      blocks, the report, and updated_files.txt for the suggestion PR.
# Settings: config/analysis-suggest.yml; wording: config/analysis-texts.yml
# (both overridable per project). Design: dev-notes/analysis-suggest.md.
# Logic lives in R/functions/shared/ and R/functions/analysis/, one
# function per file.

library(httr2)
library(jsonlite)
library(purrr)

functions_dir <- if (dir.exists("R/functions/analysis")) {
  "R/functions"
} else {
  ".shared-workflows/R/functions"
}
walk(list.files(file.path(functions_dir, c("shared", "analysis")), pattern = "\\.R$", full.names = TRUE), source)
use_recorded_answers()  # self-test mode only (input self-test-fixture)

# The Claude client (profile "datashield-analysis" of config/claude.yml);
# the prompt templates are in the context below.
analysis_claude <- claude_client("datashield-analysis")
shared_root <- dirname(dirname(functions_dir))  # "." or ".shared-workflows"
# Project files at the same paths are merged over the shared defaults.
settings <- check_analysis_settings(read_config_yaml("config/analysis-suggest.yml"))
texts <- read_config_yaml("config/analysis-texts.yml")

gh_token       <- Sys.getenv("GH_TOKEN")  # read-only here: open gap issues, the bot's open pull request
repo           <- Sys.getenv("GITHUB_REPOSITORY")
# The branch the scripts are for: the pushed one, or the base of the bot's
# pull request when a box in it was ticked (pull_request: edited).
branch         <- Sys.getenv("BRANCH", Sys.getenv("GITHUB_REF_NAME"))
plan_file      <- Sys.getenv("PLAN_FILE", "config/analysis-plan.yml")
dsanalysis_dir <- Sys.getenv("DSANALYSIS_DIR", ".dsanalysis")
dsanalysis_version <- record_dsanalysis_version(dsanalysis_dir)
summary_file   <- Sys.getenv("GITHUB_STEP_SUMMARY")
paths          <- settings$paths
# File and profile names the texts mention ({{MAIN}} etc. in analysis-texts.yml).
names_in_texts <- list(MAIN = paths$main, DEPENDENCIES = paths$dependencies,
  TESTING = settings$profiles$testing, PRODUCTION = settings$profiles$production)

write_outputs <- function(report, updated) {
  writeLines(updated, "updated_files.txt")
  if (length(report) > 0) {
    report <- c(report, "", provenance_footer())
    writeLines(report, "suggestion_report.md")
    if (nzchar(summary_file)) {
      write(report, summary_file, append = TRUE)
    }
    message(paste(report, collapse = "\n"))
  }
}

# --- 1. The plan -----------------------------------------------------------------

# The input variables-file, else the settings' paths$variables.
variables_file <- Sys.getenv("VARIABLES_FILE")
if (!nzchar(variables_file)) variables_file <- paths$variables %||% ""
plan <- tryCatch(read_analysis_plan(plan_file, settings$variable_types, texts, variables_file), error = function(e) {
  msg <- conditionMessage(e)
  if (nzchar(summary_file)) {
    write(c(texts$report$plan_errors_heading, "", "```", msg, "```"), summary_file, append = TRUE)
  }
  stop(msg, call. = FALSE)
})
plan_text <- paste(readLines(plan_file, warn = FALSE), collapse = "\n")
# The variables file (dsAnalysis's initVariables(), or written by hand)
# goes to Claude with the plan; it is the only source of variables.
if (isTRUE(plan$variables_from_file)) {
  plan_text <- paste0(plan_text, "\n\n# ---- ", variables_file,
                      if (plan$variables_ignored > 0) " (the variables; the plan's own variables: section is ignored)" else " (the variables)",
                      " ----\n", paste(readLines(variables_file, warn = FALSE), collapse = "\n"))
}

# --- 2. What to write --------------------------------------------------------------

usable <- usable_server_packages(plan, texts, unlist(settings$not_for_dslite))
# Planned packages (not on the servers yet): the plan's planned-packages and
# the boxes of the bot's open pull request (the edited description itself
# when a box was just ticked). The plan line follows the boxes, so a
# planned package stays planned once the pull request is merged.
pr_body <- if (identical(Sys.getenv("GITHUB_EVENT_NAME"), "pull_request")) {
  jsonlite::read_json(Sys.getenv("GITHUB_EVENT_PATH"))$pull_request$body %||% ""
} else if (nzchar(gh_token) && nzchar(repo) && nzchar(branch)) {
  fetch_suggestion_pr_body(paste0("bot-suggest/analysis/", gsub("/", "-", branch)))
}
planned_marker <- settings$markers$planned_packages
planned <- planned_packages(plan, readLines(plan_file, warn = FALSE), read_package_boxes(pr_body), usable$packages$package, planned_marker)
# The plan line gets the version each planned package was tested with
# (below, after the install); a package without a known version yet (just
# ticked, nothing to draft) is left for the next run.
plan_line_changed <- if (all(nzchar(planned))) update_plan_planned_packages(plan_file, planned, planned_marker) else FALSE

existing <- find_bot_step_files(paths$scripts)
classified <- classify_plan_steps(plan, existing, texts, names_in_texts, names(planned))
steps <- classified$steps
to_write <- classified$to_write
if (length(to_write) == 0) {
  write_outputs(texts$report$nothing_to_do, if (plan_line_changed) plan_file else character(0))
  quit(save = "no")
}

# --- 3. Packages -------------------------------------------------------------------

if (length(plan$variables_left_out) > 0) {
  message("Variables of ", variables_file, " left out: ", paste(plan$variables_left_out, collapse = ", "))
}
catalogue <- read_package_catalogue(plan$`package-catalogue` %||% settings$package_catalogue)
functions <- read_function_catalogue(settings$function_catalogue)
# Which catalogue packages may be suggested: the plan's package-status, else the
# settings'. Whether a method is missing is judged against all packages.
statuses <- unlist(plan$`package-status` %||% settings$package_status)
installed <- install_study_packages(usable$packages, catalogue, settings$client_suffix, texts)
notes <- c(usable$notes, installed$notes)
# The planned packages are installed for the test run too; the scripts that
# use them are marked.
planned_installed <- install_study_packages(data.frame(package = names(planned) %||% character(0), version = unname(planned)), catalogue, settings$client_suffix, texts)
notes <- c(notes, planned_installed$notes)
# Recorded in the plan with the version tested, so later runs keep it.
tested_planned <- planned_installed$versions[names(planned_installed$versions) %in% names(planned)]
plan_line_changed <- update_plan_planned_packages(plan_file, tested_planned, planned_marker) || plan_line_changed
planned_clients <- setNames(
  vapply(planned_installed$servers, client_package_name, character(1), catalogue = catalogue, suffix = settings$client_suffix),
  planned_installed$servers)
planned_clients <- planned_clients[!is.na(planned_clients) & planned_clients %in% planned_installed$clients]
installed$servers <- c(installed$servers, planned_installed$servers)
installed$clients <- c(installed$clients, planned_installed$clients)
if (nzchar(planned_installed$tested_with)) {
  installed$tested_with <- paste0(installed$tested_with, ", ", fill_template(texts$report$planned_tested_with, list(PACKAGES = planned_installed$tested_with)))
}
if (plan$variables_ignored > 0) {
  notes <- c(notes, fill_template(texts$notes$variables_ignored, list(FILE = variables_file, COUNT = plan$variables_ignored)))
}
if (length(plan$variables_left_out) > 0) {
  notes <- c(notes, fill_template(texts$notes$variables_left_out, list(FILE = variables_file,
    NAMES = paste(sprintf("`%s`", plan$variables_left_out), collapse = ", "))))
}
if ("retired" %in% statuses) {
  notes <- c(notes, texts$notes$retired_included)
}
if (length(installed$clients) == 0) {
  stop("No client package could be installed for the studies' server packages; see the messages above.", call. = FALSE)
}

# --- 4. Mock data, DSLite setup, login file -----------------------------------------

# The plan's mock-data: `plan` (default) generates it from the plan;
# a folder name uses the analyst's own (dsAnalysis's initMockData()),
# checked first, never replaced, and not committed by the bot.
mock_choice <- plan$`mock-data` %||% "plan"
if (identical(mock_choice, "plan")) {
  mock <- generate_mock_data(plan, settings$mock_data)
  mock_folder <- settings$mock_data$folder
  mock_paths <- write_mock_data(mock, file.path(paths$mock_data, mock_folder))
  mock_servers <- names(mock)
  notes <- c(notes, texts$report$mock_data_plan)
} else {
  mock_folder <- check_project_mock_data(mock_choice, plan, paths$mock_data, settings$mock_data$folder, texts)
  mock_paths <- list(written = character(0), removed = character(0))
  mock_servers <- vapply(plan$studies, function(s) s$server, character(1))
  notes <- c(notes, fill_template(texts$report$mock_data_project, list(FOLDER = file.path(paths$mock_data, mock_folder))))
}
login_files <- project_login_files(paths, settings$profiles)
login <- check_login_file(login_files$production, plan, settings$credential_pattern, texts)
notes <- c(notes, login$notes)
setup_file <- update_dslite_setup(login_files$testing, dsanalysis_dir, mock_folder, mock_servers,
  installed$servers, settings$markers$dslite_mock_data, plan$symbol, login$connections)
if (is.null(setup_file)) {
  stop(sprintf("The project needs the dsAnalysis DSLite setup (%s) for the test run.", login_files$testing), call. = FALSE)
}


# --- 5. Claude, checks and test run ---------------------------------------------------

excluded <- Filter(Negate(is.null), settings$excluded_functions)
reference <- client_function_reference(installed$clients, names(excluded))
catalogue_prompt <- format_catalogue_for_prompt(catalogue, functions, c(installed$servers, installed$clients), settings$client_suffix, statuses)
context <- list(
  connections = login$connections,
  symbol = plan$symbol,
  servers = vapply(plan$studies, function(s) s$server, character(1)),
  function_reference = reference$text,
  excluded_functions = format_excluded_functions(excluded),
  untestable_functions = format_excluded_functions(settings$dslite_untestable),
  code_style = if (length(unlist(settings$code_style)) > 0) paste0("- ", unlist(settings$code_style), collapse = "\n"),
  catalogue_text = catalogue_prompt$text,
  catalogue_names = catalogue_prompt$names,
  catalogue_functions = catalogue_prompt$functions,
  planned_text = if (length(planned_clients) > 0) paste(sprintf("%s (client %s)", names(planned_clients), planned_clients), collapse = ", "),
  planned_clients = planned_clients,
  # The fixed start of the issue title template marks the gap issues.
  gap_issues = fetch_gap_issues(settings$gap_issue_repo, sub("\\{\\{.*$", "", texts$issue$title), settings$gap_issues_max),
  existing_steps = format_existing_steps(sort(existing$path[!existing$step %in% to_write])),
  plan_text = plan_text,
  max_lines = settings$max_script_lines,
  numbers = assign_step_numbers(to_write, existing, paths$scripts, settings$numbering),
  header_values = list(PLAN_FILE = plan_file, TESTED_WITH = installed$tested_with,
                       DRAFTED_WITH = drafted_with(dsanalysis_version, analysis_claude$config$model)),
  claude = analysis_claude,
  prompt_template = read_text_file("prompts/analysis-script-prompt.md"),
  repair_template = read_text_file("prompts/analysis-repair-prompt.md")
)
checks <- list(
  reference = reference,
  variables = vapply(plan$variables, function(v) v$name, character(1)),
  login_file = login_files$testing,
  # Steps that run only on some studies (the step's `studies` list).
  step_studies = Filter(length, setNames(lapply(plan$steps, function(s) unlist(s$studies)), vapply(plan$steps, function(s) s$id, character(1))))
)

# The agent (settings `engine`): Claude Code on the analyst's subscription
# (CLAUDE_CODE_OAUTH_TOKEN, always the agent) or on the WIF token.
oauth <- Sys.getenv("CLAUDE_CODE_OAUTH_TOKEN")
api_key <- Sys.getenv("ANTHROPIC_API_KEY")
engine <- if (nzchar(oauth)) "agent" else settings$engine %||% "agent"
if (!nzchar(oauth) && !nzchar(api_key)) {
  stop("No Claude credential: pass claude-code-oauth-token, or the three Anthropic WIF secrets.", call. = FALSE)
}
if (engine == "agent") {
  # Model and effort come from the datashield-analysis profile, which the
  # workflow inputs model and effort replace; a project's own agent.model /
  # agent.effort (read until 2026-12-02) are no longer used.
  profile <- analysis_claude$config
  old_keys <- intersect(c("model", "effort"), names(Filter(function(x) nzchar(x %||% ""), settings$agent[c("model", "effort")])))
  if (length(old_keys)) {
    message(sprintf("Note: agent.%s in config/analysis-suggest.yml is no longer used; set the workflow input%s %s instead.",
                    paste(old_keys, collapse = " and agent."), if (length(old_keys) > 1) "s" else "", paste(old_keys, collapse = " and ")))
  }
  context$agent <- list(
    bin = Sys.getenv("CLAUDE_BIN", "claude"),
    model = profile$model %||% "",
    effort = profile$effort %||% "",
    max_turns = settings$agent$max_turns %||% 40,
    timeout_seconds = 60 * (settings$agent$timeout_minutes %||% 20),
    deny = c(login_files$production, ".Renviron"),
    env = if (nzchar(oauth)) c(CLAUDE_CODE_OAUTH_TOKEN = oauth) else c(ANTHROPIC_AUTH_TOKEN = api_key),
    login_file = login_files$testing,
    profile = settings$profiles$testing,
    helper = file.path(shared_root, "R", "try_analysis_code.R"),
    template = read_text_file("prompts/analysis-agent.md"),
    untestable = names(Filter(Negate(is.null), settings$dslite_untestable))
  )
  message(sprintf("Drafting with the agent (Claude Code, %s).", if (nzchar(oauth)) "subscription" else "WIF token"))
}

# Scripts of steps being rewritten, to restore them if the new version fails.
rewritten <- existing[existing$step %in% to_write, ]
old_content <- setNames(lapply(rewritten$path, readLines, warn = FALSE), rewritten$path)

# One step at a time, in plan order; a step waits while one it depends on
# fails (the plan's depends_on, else all earlier steps). Failed scripts are
# shown in the job log before they are removed.
drafted <- draft_steps_in_order(to_write, plan, steps, existing, context, checks, settings, texts, rewritten, old_content)
notes <- c(notes, drafted$notes)
# Variables a step uses that some of its studies don't have (the variables
# file's `studies`): only a note, the analyst chose the studies.
plan_servers <- vapply(plan$studies, function(s) s$server, character(1))
for (id in names(drafted$candidate)) {
  code <- paste(unlist(lapply(drafted$candidate[[id]][file.exists(drafted$candidate[[id]])], readLines, warn = FALSE)), collapse = "\n")
  notes <- c(notes, check_variable_availability(id, code, checks$step_studies[[id]], plan$variables, plan$symbol, plan_servers, texts))
}

# --- 6. Results ------------------------------------------------------------------------

settled <- settle_step_results(steps, to_write, drafted, rewritten, old_content, texts)
steps <- verify_note_issues(verify_note_functions(settled$steps, functions, settings$client_suffix), context$gap_issues)
updated <- character(0)
if (length(settled$written_files) > 0) {
  replaced <- setdiff(rewritten$path[!file.exists(rewritten$path)], settled$written_files)
  notes <- c(notes, update_project_blocks(steps, installed, catalogue, settings, texts, catalogue_prompt$suggested, planned_clients))
  updated <- c(settled$written_files, replaced, mock_paths$written, mock_paths$removed, setup_file, paths$main, paths$dependencies)
}
if (plan_line_changed) {
  updated <- c(updated, plan_file)
}
# Which scripts need which planned package (their header lines), for the
# report's boxes.
final_files <- find_bot_step_files(paths$scripts)

# Objects the scripts create but never use (all bot scripts, since a later
# step may use what an earlier one creates): reported for the analyst.
unused <- find_unused_objects(sort(find_bot_step_files(paths$scripts)$path), unlist(settings$inspection_functions))
for (f in names(unused)) {
  notes <- c(notes, fill_template(texts$notes$unused_objects, list(FILE = f, OBJECTS = paste(sprintf("`%s`", unused[[f]]), collapse = ", "))))
}

report <- format_analysis_report(list(
  # Unchanged steps, and edited ones whose plan entry didn't change, need no mention.
  steps = Filter(function(s) !s$status %in% c("unchanged", "edited") || !is.null(s$error), steps),
  notes = unique(notes), tested_with = installed$tested_with, gap_issue_repo = settings$gap_issue_repo,
  names = names_in_texts,
  package_status = lapply(catalogue, function(p) p$status),
  suggested = catalogue_prompt$suggested,
  planned = planned, planned_versions = planned_installed$tested_with,
  needs = final_files[nzchar(final_files$needs), c("step", "needs")],
  max_package_boxes = settings$max_package_boxes %||% 3,
  box_wait_minutes = Sys.getenv("BOX_WAIT_MINUTES", "0"),
  cleanup_branch = if (has_branch_cleanup()) paste0("bot-suggest/analysis/", gsub("/", "-", branch)) else "",
  gap_issues = context$gap_issues
), texts)
write_outputs(report, updated)
