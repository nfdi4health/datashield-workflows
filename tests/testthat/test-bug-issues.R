test_that("bug_issue_levels() turns the lowest confidence into the levels that open an issue", {
  expect_equal(bug_issue_levels("", list("high")), "high")
  expect_equal(bug_issue_levels("", NULL), "high")
  expect_equal(bug_issue_levels("", list()), character(0))
  expect_equal(bug_issue_levels("high", list("medium")), "high")
  expect_equal(bug_issue_levels(" medium ", NULL), c("high", "medium"))
  expect_equal(bug_issue_levels("low", NULL), c("high", "medium", "low"))
  expect_equal(bug_issue_levels("none", list("high")), character(0))
  expect_error(bug_issue_levels("hihg", NULL), "bug-issue-min-confidence is 'hihg'")
})

test_that("create_roxygen_bug_issue() opens one issue per file and names the findings in a repeat", {
  posted <- NULL
  local_global_mock(post_issue_once = function(title, body, context, comment = body) {
    posted <<- list(title = title, body = body, comment = comment)
    "https://github.com/o/r/issues/7"
  })
  bugs <- list(
    list(summary = "useNA is never passed on", confidence = "high", explanation = "The argument is accepted but unused."),
    list(summary = "type ignored", confidence = "high", explanation = "Always combines.")
  )
  url <- create_roxygen_bug_issue("R/ds.table.R", bugs)
  expect_equal(url, "https://github.com/o/r/issues/7")
  expect_equal(posted$title, "Possible bug in R/ds.table.R: found while reviewing the documentation")
  expect_match(posted$body, "### useNA is never passed on (high confidence)", fixed = TRUE)
  expect_match(posted$comment, "- type ignored", fixed = TRUE)
})

test_that("format_code_issues() links a finding's own issue", {
  entries <- list(list(id = 1, kind = "bug", file = "R/f.R", status = "active", sha = "abc1234",
    summary = "S", explanation = "E.", confidence = "high", issue = "https://github.com/o/r/issues/7"))
  out <- paste(format_code_issues(entries), collapse = "\n")
  expect_match(out, "([issue](https://github.com/o/r/issues/7))", fixed = TRUE)
  entries[[1]]$issue <- NULL
  expect_false(grepl("[issue]", paste(format_code_issues(entries), collapse = "\n"), fixed = TRUE))
})
