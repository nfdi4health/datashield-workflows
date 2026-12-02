test_that("as_object_list() makes Claude's arrays safe to loop over", {
  obj <- list(description = "a", reason = "new_behaviour")
  expect_equal(as_object_list(list(obj)), list(obj))
  expect_equal(as_object_list(obj), list(obj))
  expect_equal(as_object_list(NULL), list())
  expect_equal(as_object_list(list()), list())
  expect_equal(as_object_list('[{"description": "a", "reason": "new_behaviour"}]'), list(obj))
  expect_message(out <- as_object_list("not json", "tests"), "text, not a list")
  expect_equal(out, list())
  expect_message(out <- as_object_list(list(obj, "stray", 1), "tests"), "Dropping 2 of the tests")
  expect_equal(out, list(obj))
})

test_that("filter_generated_tests() survives a malformed tests field", {
  tests <- as_object_list(list(list(description = "a", reason = "new_behaviour", assertions_code = "expect_true(TRUE)"), "stray"), "tests")
  kept <- suppressMessages(filter_generated_tests(tests, "", "new_behaviour", "f"))
  expect_length(kept, 1)
})
