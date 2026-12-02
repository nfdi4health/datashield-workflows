marker <- "# bot-suggest: ticked in the suggestion PR"

test_that("read_package_boxes() reads ticked and unticked package boxes", {
  body <- paste("intro",
    "- [x] **dsSurvival** (planned): used <!-- bot-suggest-package: dsSurvival -->",
    "- [ ] **dsTidyverse** (production): x <!-- bot-suggest-package: dsTidyverse -->",
    "- [X] **dsMediation** (production): y <!-- bot-suggest-package: dsMediation -->",
    "- [ ] a box without marker", sep = "\n")
  boxes <- read_package_boxes(body)
  expect_setequal(boxes$ticked, c("dsSurvival", "dsMediation"))
  expect_equal(boxes$unticked, "dsTidyverse")
  expect_equal(read_package_boxes(NULL), list(ticked = character(0), unticked = character(0)))
})

test_that("planned_packages() joins the plan and the ticked boxes; an unticked box removes the bot's entry", {
  boxes <- list(ticked = c("dsTidyverse", "dsBase"), unticked = "dsSurvival")
  plan <- list(`planned-packages` = list(dsSurvival = "2.1.0"))
  bot_line <- sprintf("planned-packages: {dsSurvival: \"2.1.0\"}  %s", marker)
  out <- planned_packages(plan, c("symbol: D", bot_line), boxes, installed_on_studies = "dsBase", line_marker = marker)
  expect_equal(out, c(dsTidyverse = ""))
  # Written by the analyst: an unticked box doesn't remove it.
  own <- planned_packages(plan, c("planned-packages: {dsSurvival: \"2.1.0\"}"), boxes, "dsBase", marker)
  expect_equal(own, c(dsSurvival = "2.1.0", dsTidyverse = ""))
  # A plain list of names.
  expect_equal(planned_packages(list(`planned-packages` = list("dsX")), character(0), list(ticked = character(0), unticked = character(0)), character(0), marker), c(dsX = ""))
})

test_that("update_plan_planned_packages() writes, replaces and removes only its own line", {
  path <- withr::local_tempfile(fileext = ".yml")
  writeLines(c("symbol: D", "steps: []"), path)
  expect_true(update_plan_planned_packages(path, c(dsTidyverse = ""), marker))
  expect_match(readLines(path)[4], "^planned-packages: \\{dsTidyverse: \"\"\\}  # bot-suggest")
  expect_false(update_plan_planned_packages(path, c(dsTidyverse = ""), marker))
  expect_true(update_plan_planned_packages(path, c(dsSurvival = "2.1.0", dsTidyverse = ""), marker))
  expect_match(paste(readLines(path), collapse = "\n"), "dsSurvival: \"2.1.0\", dsTidyverse: \"\"", fixed = TRUE)
  expect_true(update_plan_planned_packages(path, character(0), marker))
  expect_false(any(grepl("planned-packages", readLines(path))))
  # The analyst's own entry is never touched.
  writeLines(c("symbol: D", "planned-packages: [dsX]"), path)
  expect_false(update_plan_planned_packages(path, c(dsY = ""), marker))
  expect_equal(readLines(path), c("symbol: D", "planned-packages: [dsX]"))
})

test_that("step_packages_changed() redrafts when a possible package is planned or a needed one is not", {
  own <- data.frame(needs = "", possible = "dsTidyverse, dsSurvival")
  expect_true(step_packages_changed(own, "dsTidyverse"))
  expect_false(step_packages_changed(own, character(0)))
  needs <- data.frame(needs = "dsTidyverse", possible = "")
  expect_false(step_packages_changed(needs, "dsTidyverse"))
  expect_true(step_packages_changed(needs, character(0)))
})

test_that("assemble_step_files() and find_bot_step_files() carry the package lines", {
  texts <- read_config_yaml("config/analysis-texts.yml")
  dir <- withr::local_tempdir()
  settings <- list(max_script_lines = 150, max_file_title_chars = 40, paths = list(scripts = dir))
  step <- list(id = "tidy", title = "Tidy")
  notes <- list(list(kind = "other_package", package = "dsMediation", text = "x"))
  built <- assemble_step_files(step, list(list(purpose = "Do it", code = "ds.mutate(x)")), "02", "abc123",
    list(PLAN_FILE = "p.yml", TESTED_WITH = "t", DRAFTED_WITH = "d"), notes, settings, texts, needs = "dsTidyverse")
  writeLines(built$files[[1]]$lines, built$files[[1]]$path)
  found <- find_bot_step_files(dir)
  expect_equal(found$needs, "dsTidyverse")
  expect_equal(found$possible, "dsMediation")
  expect_false(found$edited)
})

test_that("format_package_boxes() ticks planned packages, boxes the suggested ones and writes the request", {
  texts <- read_config_yaml("config/analysis-texts.yml")$report
  other <- list(
    list(package = "dsMediation", `function` = "ds.mediate", text = "mediation", step_title = "Mediation"),
    list(package = "dsA", `function` = "", text = "a1", step_title = "S1"),
    list(package = "dsA", `function` = "", text = "a2", step_title = "S2")
  )
  r <- list(planned = c(dsTidyverse = ""), planned_versions = "dsTidyverseClient 1.0.1 (server: dsTidyverse 1.0.1)",
    needs = data.frame(step = "tidy", needs = "dsTidyverse"), package_status = list(dsMediation = "production", dsA = "production"),
    plan_servers = c("study1", "study2"), max_package_boxes = 1, names = list(DEPENDENCIES = "dependencies.R"))
  out <- format_package_boxes(other, r, texts)
  text <- paste(out, collapse = "\n")
  expect_match(text, "- [x] **dsTidyverse** (planned, tested with 1.0.1): used in `tidy`. <!-- bot-suggest-package: dsTidyverse -->", fixed = TRUE)
  # dsA (two steps) first, with a box; dsMediation over the limit, without one.
  # The box line names the steps; what the package would do is collapsed below it.
  expect_match(text, "- [ ] **dsA** (production): for *S1*, *S2* <!-- bot-suggest-package: dsA -->", fixed = TRUE)
  expect_match(text, "  <details><summary>What it would do</summary>\n\n  - *S1*: a1\n  - *S2*: a2\n\n  </details>", fixed = TRUE)
  expect_match(text, "\n- **dsMediation** (production): for *Mediation*\n", fixed = TRUE)
  expect_match(text, "  - *Mediation* (`ds.mediate()`): mediation", fixed = TRUE)
  # Both read the boxes from the same lines as before.
  expect_equal(read_package_boxes(text), list(ticked = "dsTidyverse", unticked = "dsA"))
  # The wait before a box run is only mentioned when there is one.
  expect_false(grepl("minute(s) after your last tick", text, fixed = TRUE))
  waiting <- paste(format_package_boxes(other, c(r, list(box_wait_minutes = "2")), texts), collapse = "\n")
  expect_match(waiting, "starts 2 minute(s) after your last tick", fixed = TRUE)
  expect_false(grepl("after your last tick", paste(format_package_boxes(other, c(r, list(box_wait_minutes = "0")), texts), collapse = "\n"), fixed = TRUE))
  expect_match(text, "dsTidyverse (version 1.0.1) on the servers study1, study2", fixed = TRUE)
  expect_equal(format_package_boxes(list(), list(planned = character(0)), texts), character(0))
})

test_that("planned_packages() returns an empty named vector when nothing is planned", {
  out <- planned_packages(list(), character(0), list(ticked = character(0), unticked = character(0)), "dsBase", marker)
  expect_length(out, 0)
  expect_equal(names(out), character(0))
})

test_that("declaring the packages once gives the same step hashes as per study", {
  old <- list(symbol = "D", studies = list(list(server = "a", packages = list(dsBase = "6.3.5")), list(server = "b", packages = list(dsBase = "6.3.5"))))
  new <- list(symbol = "D", packages = list(dsBase = "6.3.5"), studies = list("a", "b"))
  step <- list(id = "x", title = "X")
  expect_equal(step_plan_hash(expand_plan_studies(new), step), step_plan_hash(expand_plan_studies(old), step))
})

test_that("a newline added at the end of a step's text keeps its hash", {
  plan <- list(symbol = "D", studies = list("study1"), variables = list())
  step <- list(id = "a", description = "Mean BMI by sex")
  later <- list(id = "a", description = "Mean BMI by sex\n")
  expect_equal(step_plan_hash(plan, later), step_plan_hash(plan, step))
  expect_false(identical(step_plan_hash(plan, list(id = "a", description = "Median BMI")), step_plan_hash(plan, step)))
})
