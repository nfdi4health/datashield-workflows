test_that("a rebuilt report keeps the provenance of the run that made it", {
  old <- c("**Summary:** x", "<sub>Made with claude-opus-5 · prompts ab · config cd · datashield-workflows main (1234567)</sub>",
           "<!-- bot-suggest-provenance: {\"model\":{\"test-review\":\"claude-opus-5\"}} -->")
  new <- c("**Summary:** y", "<sub>Made with no Claude call · prompts - · config - · datashield-workflows main (7654321)</sub>",
           "<!-- bot-suggest-provenance: {\"model\":[]} -->", "<!-- bot-suggest-state: z -->")
  out <- keep_old_provenance(new, old)
  expect_equal(out[2], old[2])
  expect_equal(out[3], old[3])
  expect_equal(out[c(1, 4)], new[c(1, 4)])
  expect_equal(keep_old_provenance(new, "**Summary:** x"), new)
})
