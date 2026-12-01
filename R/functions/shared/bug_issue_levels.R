# The confidence levels at which a possible bug in the code also gets its
# own issue — the same rule for the roxygen and the test bot, with or
# without a pull request (user, 2026-12-01). From the
# bug-issue-min-confidence input, the lowest confidence that opens an
# issue: "high" (only high), "medium" (high and medium), "low" (all), or
# "none" (never an issue; the bugs stay in the bot's report). Empty:
# possible_bugs$open_issue in config/suggestion-policy.yml (a list of
# levels; an empty list: none), else high. Stops the run on anything else,
# so a typo fails loudly.
bug_issue_levels <- function(input, configured) {
  input <- trimws(input)
  if (!nzchar(input)) {
    if (is.null(configured)) {
      return("high")
    }
    return(as.character(unlist(configured)))
  }
  switch(input,
    none = character(0),
    high = "high",
    medium = c("high", "medium"),
    low = c("high", "medium", "low"),
    stop(sprintf("bug-issue-min-confidence is '%s' - use high, medium, low or none.", input), call. = FALSE)
  )
}
