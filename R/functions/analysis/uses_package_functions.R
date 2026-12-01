# The planned client packages whose exported functions a step's code
# calls (`code`, the step's lines), e.g. ds.mutate( of dsTidyverseClient.
# `planned_clients` maps server package -> client package. Returns the
# server package names, for the script header ("needs on the servers").
uses_package_functions <- function(code, planned_clients) {
  text <- paste(code, collapse = "\n")
  used <- vapply(names(planned_clients), function(server) {
    client <- planned_clients[[server]]
    if (!requireNamespace(client, quietly = TRUE)) {
      return(FALSE)
    }
    exports <- getNamespaceExports(client)
    any(vapply(exports, function(fn) grepl(sprintf("(^|[^A-Za-z0-9._])%s\\s*\\(", gsub(".", "\\.", fn, fixed = TRUE)), text), logical(1)))
  }, logical(1))
  names(planned_clients)[used]
}
