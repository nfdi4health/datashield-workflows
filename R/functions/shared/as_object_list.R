# Claude's array fields, made safe to loop over: a list of objects (named
# lists). Tool answers have arrived with an array as a JSON string, as a
# single object instead of an array, or with an element that isn't an
# object (seen 2026-12-02: the test bot stopped with "$ operator is
# invalid for atomic vectors"). A string is parsed as JSON, a single
# object is wrapped, and elements that still aren't objects are dropped
# with a message naming `what`, so one odd answer costs those items, not
# the run.
as_object_list <- function(x, what = "items") {
  if (is.null(x) || length(x) == 0) {
    return(list())
  }
  if (is.character(x) && length(x) == 1) {
    parsed <- tryCatch(jsonlite::fromJSON(x, simplifyVector = FALSE), error = function(e) NULL)
    if (is.null(parsed)) {
      message(sprintf("Dropping %s: the answer was text, not a list.", what))
      return(list())
    }
    x <- parsed
  }
  if (is.list(x) && !is.null(names(x)) && all(nzchar(names(x)))) {
    x <- list(x)
  }
  if (!is.list(x)) {
    message(sprintf("Dropping %s: the answer wasn't a list.", what))
    return(list())
  }
  ok <- vapply(x, function(e) is.list(e) && !is.null(names(e)), logical(1))
  if (any(!ok)) {
    message(sprintf("Dropping %d of the %s: not objects.", sum(!ok), what))
  }
  unname(x[ok])
}
