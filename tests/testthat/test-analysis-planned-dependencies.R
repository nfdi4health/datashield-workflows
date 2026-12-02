test_that("planned packages go with the ones not yet on the servers, not with the studies' clients", {
  settings <- yaml::read_yaml(normalizePath(test_path("../../config/analysis-suggest.yml")))
  texts <- yaml::read_yaml(normalizePath(test_path("../../config/analysis-texts.yml")))
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  settings$paths$main <- "main.R"
  settings$paths$dependencies <- "dependencies.R"
  settings$paths$scripts <- "R"
  dir.create("R")
  writeLines(c(settings$markers$main_start, settings$markers$main_end), "main.R")
  writeLines(c(settings$markers$dependencies_start, settings$markers$dependencies_end), "dependencies.R")
  installed <- list(clients = c("dsBaseClient", "dsTidyverseClient"), servers = c("dsBase", "dsTidyverse"))
  catalogue <- data.frame(package = character(0))
  local_global_mock(client_package_name = function(p, catalogue, suffix) paste0(p, "Client"))
  update_project_blocks(list(), installed, catalogue, settings, texts, planned = c(dsTidyverse = "dsTidyverseClient"))
  deps <- readLines("dependencies.R")
  expect_true("library(dsBaseClient)" %in% deps)
  expect_false("library(dsTidyverseClient)" %in% deps)
  expect_false("library(dsTidyverse)" %in% deps)
  expect_true("# library(dsTidyverseClient)" %in% deps)
  expect_true("# library(dsTidyverse)" %in% deps)
})
