# The hidden comment holding a closed bot PR's outcome record, compressed
# JSON like the state (pack_hidden_json()). Kept within `max_chars`: edit
# texts are dropped first, then review comments; if it still doesn't fit,
# "" (no record).
encode_outcome_record <- function(record, max_chars = 20000) {
  encode <- function(r) {
    sprintf("<!-- bot-suggest-outcome: %s -->", pack_hidden_json(r, na = "null"))
  }
  out <- encode(record)
  if (nchar(out) > max_chars) {
    record$findings <- lapply(record$findings, function(f) { f$proposed <- NULL; f$final <- NULL; f })
    record$texts_dropped <- TRUE
    out <- encode(record)
  }
  if (nchar(out) > max_chars) {
    record$comments <- NULL
    record$comments_dropped <- TRUE
    out <- encode(record)
  }
  if (nchar(out) > max_chars) {
    message(sprintf("The outcome record (%d characters) doesn't fit into the PR description; none is written.", nchar(out)))
    return("")
  }
  out
}
