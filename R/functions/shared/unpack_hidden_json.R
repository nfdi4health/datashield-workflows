# Reads what pack_hidden_json() wrote: base64 of gzip-compressed JSON, or
# of plain JSON (starts with "{"; hidden comments written before
# 2026-12-02). Returns the parsed list.
unpack_hidden_json <- function(encoded) {
  raw <- jsonlite::base64_dec(encoded)
  if (length(raw) > 0 && raw[1] != as.raw(0x7b)) {
    raw <- memDecompress(raw, type = "gzip")
  }
  jsonlite::fromJSON(rawToChar(raw), simplifyVector = FALSE)
}
