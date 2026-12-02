# The hidden comment that carries the findings in a bot PR's
# description, read back by decode_suggestion_state() on the next run.
# Compressed JSON (pack_hidden_json()).
# Kept within `max_chars`: if the state is too long, crossed-out entries
# are dropped first (they are only shown, never compared again), oldest
# first; if it is still too long, there is no state at all ("") rather
# than a cut one (finish_suggestion_report() then says so in the report).
encode_suggestion_state <- function(state, max_chars = 25000) {
  encode <- function(entries) {
    sprintf("<!-- bot-suggest-state: %s -->", pack_hidden_json(list(entries = entries, next_id = state$next_id)))
  }
  entries <- state$entries
  out <- encode(entries)
  while (nchar(out) > max_chars) {
    crossed <- which(vapply(entries, function(e) !identical(e$status, "active"), logical(1)))
    if (length(crossed) == 0) {
      message(sprintf("The suggestion state (%d characters) doesn't fit into the PR description; it is left out.", nchar(out)))
      return("")
    }
    entries <- entries[-crossed[1]]
    out <- encode(entries)
  }
  out
}
