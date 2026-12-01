# Provenance of a bot's report: models, prompts, configs and commit, as a
# visible line and a hidden marker.

test_that("provenance_footer() reports what the run recorded", {
  withr::local_options(bot.provenance = NULL, bot.shared_root = withr::local_tempdir())
  writeLines(strrep("a", 40), file.path(getOption("bot.shared_root"), ".commit"))
  record_provenance("model", "roxygen-review", "claude-sonnet-5")
  record_provenance("prompt", "prompts/x.md", short_hash("text"))
  record_provenance("config", "config/y.yml", short_hash(list(a = 1)))
  out <- provenance_footer()
  expect_length(out, 2)
  expect_match(out[1], "claude-sonnet-5")
  expect_match(out[1], "datashield-workflows aaaaaaa")
  data <- jsonlite::fromJSON(sub("^<!-- bot-suggest-provenance: (.*) -->$", "\\1", out[2]))
  expect_equal(data$commit, strrep("a", 40))
  expect_equal(data$model$`roxygen-review`, "claude-sonnet-5")
  expect_equal(data$prompt$`prompts/x.md`, short_hash("text"))
})

test_that("short_hash() tells versions apart and keeps no '--' in the marker", {
  expect_false(identical(short_hash("a"), short_hash("b")))
  expect_equal(nchar(short_hash(list(1, 2))), 10)
  withr::local_options(bot.provenance = NULL, bot.shared_root = withr::local_tempdir())
  record_provenance("config", "a--b.yml", "x")
  expect_false(grepl("--", sub("^<!-- bot-suggest-provenance: (.*) -->$", "\\1", provenance_footer()[2]), fixed = TRUE))
})

test_that("reading a prompt or config records it", {
  withr::local_options(bot.provenance = NULL)
  read_config_yaml("config/claude.yml")
  expect_true("config/claude.yml" %in% names(getOption("bot.provenance")$config))
})

test_that("the footer names the release of datashield-workflows and the tools used", {
  withr::local_options(bot.provenance = NULL, bot.shared_root = withr::local_tempdir())
  root <- getOption("bot.shared_root")
  writeLines(strrep("b", 40), file.path(root, ".commit"))
  writeLines("v1.2.3 + 4 commits", file.path(root, ".version"))
  record_provenance("tool", "dsAnalysis", "1.0.0 (a1b2c3d)")
  out <- provenance_footer()
  expect_match(out[1], "datashield-workflows v1.2.3 + 4 commits (bbbbbbb) · dsAnalysis 1.0.0 (a1b2c3d)", fixed = TRUE)
  data <- jsonlite::fromJSON(sub("^<!-- bot-suggest-provenance: (.*) -->$", "\\1", out[2]))
  expect_equal(data$version, "v1.2.3 + 4 commits")
  expect_equal(data$tool$dsAnalysis, "1.0.0 (a1b2c3d)")

  # before the first release: the commit alone; outside a run: "local"
  writeLines("", file.path(root, ".version"))
  expect_equal(workflow_release()$label, "bbbbbbb")
  expect_equal(workflow_release(withr::local_tempdir())$label, "local")
})

test_that("the analysis scripts say what drafted them", {
  withr::local_options(bot.provenance = NULL, bot.shared_root = withr::local_tempdir())
  writeLines(strrep("c", 40), file.path(getOption("bot.shared_root"), ".commit"))
  writeLines("v2.0.0", file.path(getOption("bot.shared_root"), ".version"))
  dir <- withr::local_tempdir()
  writeLines(c("Package: dsAnalysis", "Version: 1.4.0"), file.path(dir, "DESCRIPTION"))
  label <- record_dsanalysis_version(dir)                  # no git checkout here: the version alone
  expect_equal(label, "1.4.0")
  expect_equal(getOption("bot.provenance")$tool$dsAnalysis, "1.4.0")
  expect_equal(drafted_with(label, "claude-opus-5"),
               "datashield-workflows v2.0.0 (ccccccc), dsAnalysis 1.4.0, claude-opus-5")
  expect_equal(record_dsanalysis_version(withr::local_tempdir()), "")
})
