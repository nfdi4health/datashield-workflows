# The plan's `mock-data` and per-step `studies` fields: validation, the
# analyst's own mock data, and the datasources check for subset steps.

texts <- yaml::read_yaml(file.path(repo_root, "config", "analysis-texts.yml"))
base_plan <- list(
  symbol = "D",
  studies = list(list(server = "s1", packages = list(dsBase = "6.3.5")),
                 list(server = "s2", packages = list(dsBase = "6.3.5"))),
  variables = list(list(name = "x", type = "numeric", kind = "continuous", range = list(0, 1))),
  steps = list(list(id = "a", title = "A"))
)

test_that("validate_analysis_plan() accepts and rejects step studies", {
  ok <- base_plan
  ok$steps[[1]]$studies <- list("s2")
  expect_length(validate_analysis_plan(ok, "numeric", texts), 0)
  bad <- base_plan
  bad$steps[[1]]$studies <- list("s3")
  expect_true(any(grepl("studies must list", validate_analysis_plan(bad, "numeric", texts))))
  dup <- base_plan
  dup$steps[[1]]$studies <- list("s1", "s1")
  expect_true(any(grepl("studies must list", validate_analysis_plan(dup, "numeric", texts))))
})

test_that("validate_analysis_plan() checks mock-data", {
  ok <- base_plan
  ok$`mock-data` <- "MockData_New"
  expect_length(validate_analysis_plan(ok, "numeric", texts), 0)
  bad <- base_plan
  bad$`mock-data` <- "../elsewhere"
  expect_true(any(grepl("mock-data must be", validate_analysis_plan(bad, "numeric", texts))))
})

test_that("check_project_mock_data() needs one object per server", {
  root <- withr::local_tempdir()
  folder <- file.path(root, "Mine")
  dir.create(folder)
  s1 <- data.frame(x = 1)
  save(s1, file = file.path(folder, "s1.rda"))
  expect_error(check_project_mock_data("Mine", base_plan, root, "bot-suggest", texts), "missing: s2.rda")
  wrong <- data.frame(x = 2)
  save(wrong, file = file.path(folder, "s2.rda"))
  expect_error(check_project_mock_data("Mine", base_plan, root, "bot-suggest", texts), "s2.rda must hold one data frame named s2")
  s2 <- data.frame(x = 2)
  save(s2, file = file.path(folder, "s2.rda"))
  expect_equal(check_project_mock_data("Mine", base_plan, root, "bot-suggest", texts), "Mine")
  expect_error(check_project_mock_data("bot-suggest", base_plan, root, "bot-suggest", texts), "workflow's own folder")
  expect_error(check_project_mock_data("Nope", base_plan, root, "bot-suggest", texts), "doesn't exist")
})

test_that("check_step_datasources() flags calls on all connections in a subset step", {
  reference <- list(functions = list(
    ds.mean = list(args = c("x", "type", "datasources"), dots = FALSE),
    ds.ls = list(args = c("search.filter", "datasources"), dots = FALSE)
  ))
  code <- paste(
    'ds.mean(x = "D$x", datasources = conns[c("s2")])',
    'ds.mean(x = "D$x", datasources = conns)',
    'ds.ls()',
    sep = "\n")
  problems <- check_step_datasources(code, "s2", "conns", reference, texts)
  expect_length(problems, 2)
  expect_match(problems[1], "ds.mean")
  expect_length(check_step_datasources(code, NULL, "conns", reference, texts), 0)
})

test_that("expand_plan_studies() applies the shared packages to every study, a study's own on top", {
  plan <- list(packages = list(dsBase = "6.3.5", dsSurvival = "2.1.0"),
    studies = list("study1", list(server = "study2", packages = list(dsBase = "6.3.2", dsTidyverse = "1.0.0"))))
  out <- expand_plan_studies(plan)
  expect_equal(out$studies[[1]]$server, "study1")
  expect_equal(out$studies[[1]]$packages, list(dsBase = "6.3.5", dsSurvival = "2.1.0"))
  expect_equal(out$studies[[2]]$packages, list(dsBase = "6.3.2", dsSurvival = "2.1.0", dsTidyverse = "1.0.0"))
  # Without shared packages a study keeps its own.
  plain <- expand_plan_studies(list(studies = list(list(server = "s", packages = list(dsBase = "6.3.5")))))
  expect_equal(plain$studies[[1]]$packages, list(dsBase = "6.3.5"))
})

test_that("validate_analysis_plan() checks shared package versions once, under packages", {
  texts <- read_config_yaml("config/analysis-texts.yml")
  plan <- expand_plan_studies(list(symbol = "D", packages = list(dsBase = 6.3),
    studies = list("study1", "study2"), variables = list(list(name = "x", type = "numeric", range = list(0, 1))),
    steps = list(list(id = "a", title = "A"))))
  problems <- validate_analysis_plan(plan, "numeric", texts)
  quotes <- grep("in quotes", problems, value = TRUE)
  expect_length(quotes, 1)
  expect_match(quotes, "^packages:")
  none <- expand_plan_studies(list(symbol = "D", studies = list("study1"),
    variables = list(list(name = "x", type = "numeric", range = list(0, 1))), steps = list(list(id = "a", title = "A"))))
  expect_true(any(grepl("no server packages", validate_analysis_plan(none, "numeric", texts))))
})

test_that("study-specific-packages add to or override the shared packages of one study", {
  plan <- list(packages = list(dsBase = "6.3.5", dsSurvival = "2.1.0"), studies = list("study1", "study3"),
    `study-specific-packages` = list(study3 = list(dsBase = "6.3.2", dsMediation = "0.1.0")))
  out <- expand_plan_studies(plan)
  expect_equal(out$studies[[1]]$packages, list(dsBase = "6.3.5", dsSurvival = "2.1.0"))
  expect_equal(out$studies[[2]]$packages, list(dsBase = "6.3.2", dsSurvival = "2.1.0", dsMediation = "0.1.0"))
  # The same as the older form with a study entry of its own.
  old <- expand_plan_studies(list(packages = plan$packages,
    studies = list("study1", list(server = "study3", packages = list(dsBase = "6.3.2", dsMediation = "0.1.0")))))
  expect_equal(step_plan_hash(out, list(id = "a")), step_plan_hash(old, list(id = "a")))
})

test_that("validate_analysis_plan() names study-specific packages of an unknown study", {
  texts <- read_config_yaml("config/analysis-texts.yml")
  plan <- expand_plan_studies(list(symbol = "D", packages = list(dsBase = "6.3.5"), studies = list("study1"),
    `study-specific-packages` = list(studyX = list(dsBase = "6.3.2")),
    variables = list(list(name = "x", type = "numeric", range = list(0, 1))), steps = list(list(id = "a", title = "A"))))
  expect_true(any(grepl("not a study: studyX", validate_analysis_plan(plan, "numeric", texts), fixed = TRUE)))
})
