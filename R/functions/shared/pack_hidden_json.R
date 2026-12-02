# Packs `x` for a hidden comment in a PR description (the suggestion
# state, the outcome record): JSON, gzip-compressed (test code shrinks to
# about a fifth) and base64-encoded, so no text inside can end the HTML
# comment early. `...` goes to jsonlite::toJSON() (e.g. `na`).
# unpack_hidden_json() reads it back.
pack_hidden_json <- function(x, ...) {
  json <- jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", ...)
  packed <- memCompress(charToRaw(enc2utf8(as.character(json))), type = "gzip")
  gsub("\n", "", jsonlite::base64_enc(packed))
}
