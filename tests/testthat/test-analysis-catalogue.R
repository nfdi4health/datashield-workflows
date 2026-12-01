catalogue_fixture <- function() list(
  dsBase = list(status = "production", description = "Base"),
  dsSurvival = list(status = "production", description = "Survival"),
  dsTidyverse = list(status = "development", description = "Tidyverse"),
  dsOld = list(status = "retired", description = "Old")
)
functions_fixture <- function() data.frame(
  package = c("dsSurvivalClient", "dsTidyverseClient", "dsOldClient"),
  function_name = c("ds.coxph.SLMA", "ds.mutate", "ds.oldThing"),
  title = c("Cox", "Mutate", "Old"),
  stringsAsFactors = FALSE
)

test_that("format_catalogue_for_prompt() lists every package, split by the plan's package-status", {
  out <- format_catalogue_for_prompt(catalogue_fixture(), functions_fixture(), c("dsBase", "dsBaseClient"), "Client", "production")
  expect_setequal(out$names, c("dsSurvival", "dsTidyverse", "dsOld"))
  expect_equal(out$suggested, "dsSurvival")
  expect_setequal(out$functions, c("ds.coxph.SLMA", "ds.mutate", "ds.oldThing"))
  parts <- strsplit(out$text, "Not to be suggested", fixed = TRUE)[[1]]
  expect_match(parts[1], "dsSurvival [production]", fixed = TRUE)
  expect_false(grepl("dsTidyverse", parts[1], fixed = TRUE))
  expect_match(parts[2], "dsTidyverse [development]", fixed = TRUE)
  expect_match(parts[2], "dsOld [retired]", fixed = TRUE)
})

test_that("format_analysis_report() lists a package outside package-status apart, not as a gap", {
  texts <- read_config_yaml("config/analysis-texts.yml")
  step <- list(title = "Tidy", status = "not_possible", files = character(0), error = NULL, notes = list(
    list(kind = "other_package", package = "dsTidyverse", `function` = "ds.mutate", text = "derive the categories"),
    list(kind = "other_package", package = "dsSurvival", `function` = "", text = "survival model")
  ))
  r <- list(steps = list(tidy = step), notes = character(0), tested_with = "dsBase 6.3.5", gap_issue_repo = "o/r",
    names = list(DEPENDENCIES = "dependencies.R", MAIN = "R/main.R", TESTING = "testing", PRODUCTION = "production"),
    package_status = list(dsTidyverse = "development", dsSurvival = "production"), suggested = "dsSurvival",
    gap_issues = data.frame(number = integer(0), url = character(0)))
  out <- paste(format_analysis_report(r, texts), collapse = "\n")
  expect_match(out, texts$report$unsuggested_package_heading, fixed = TRUE)
  expect_match(out, "`dsTidyverse` (development), `ds.mutate()`", fixed = TRUE)
  head_other <- regexpr(texts$report$other_package_heading, out, fixed = TRUE)
  head_unsug <- regexpr(texts$report$unsuggested_package_heading, out, fixed = TRUE)
  expect_true(head_other > 0 && head_unsug > head_other)
  expect_false(grepl(texts$report$gaps_heading, out, fixed = TRUE))
})
