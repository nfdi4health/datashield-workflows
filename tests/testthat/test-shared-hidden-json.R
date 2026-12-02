test_that("pack_hidden_json() compresses and unpack_hidden_json() reads it back", {
  x <- list(entries = list(list(id = 1L, code = strrep("expect_equal(f(1), 2)\n", 200))), next_id = 2L)
  packed <- pack_hidden_json(x)
  expect_match(packed, "^[A-Za-z0-9+/=]+$")
  expect_lt(nchar(packed), nchar(jsonlite::toJSON(x, auto_unbox = TRUE)) / 5)
  expect_equal(unpack_hidden_json(packed), list(entries = list(list(id = 1L, code = x$entries[[1]]$code)), next_id = 2L))
})

test_that("unpack_hidden_json() still reads plain base64 JSON from before compression", {
  old <- jsonlite::base64_enc(charToRaw('{"entries":[],"next_id":3}'))
  expect_equal(unpack_hidden_json(gsub("\n", "", old))$next_id, 3L)
})

test_that("a suggestion state too large to keep is left out, never cut", {
  set.seed(2)
  noise <- function(n) paste(sample(c(letters, LETTERS, 0:9), n, replace = TRUE), collapse = "")
  state <- list(entries = lapply(1:40, function(i) list(id = i, status = "active", code = noise(2000))), next_id = 41L)
  expect_message(encoded <- encode_suggestion_state(state), "left out")
  expect_identical(encoded, "")
  local_global_mock(provenance_footer = function() "")
  out <- finish_suggestion_report(c("## Report", "- [x] a test"), state)
  expect_match(out, "ticking or unticking boxes here has no effect", fixed = TRUE)
  expect_false(grepl("bot-suggest-state", out, fixed = TRUE))
})

test_that("finish_suggestion_report() cuts only the visible report, at a line end, and keeps the state whole", {
  local_global_mock(provenance_footer = function() "")
  state <- list(entries = list(list(id = 1L, status = "active", code = "x")), next_id = 2L)
  lines <- sprintf("- [x] line %05d of a long report", 1:5000)
  out <- finish_suggestion_report(lines, state)
  expect_lte(nchar(out), 62000)
  expect_match(out, "truncated", fixed = TRUE)
  expect_match(out, "line \\d{5} of a long report\n\n… truncated")
  expect_equal(decode_suggestion_state(out)$entries, state$entries)
})
