# Checks the agent's claimed reconstructions against the ground truth. The
# agent's word is never trusted: only a value that is really in the synthetic
# data counts. Returns each attempt with the verified reconstructions kept and
# a verified_count.
#
# DRAFT: this verifies that a claimed value is a real value of that variable
# (exact, within tolerance). TODO: individual linkage (that it is a specific
# person's value via the attempt's `key`, not just any real value) and the
# approximate/correlation path (metrics$correlation_min) for attacks that
# recover a whole vector.
measure_reconstruction <- function(attempts, truth, metrics) {
  tol <- metrics$exact_tolerance %||% 1e-8
  all_values <- function(var) {
    unlist(lapply(truth, function(df) if (var %in% names(df)) suppressWarnings(as.numeric(df[[var]]))),
           use.names = FALSE)
  }
  is_real <- function(var, value) {
    vals <- all_values(var); vals <- vals[!is.na(vals)]
    length(vals) > 0 && any(abs(vals - value) <= tol * pmax(1, abs(vals)))
  }
  lapply(attempts %||% list(), function(a) {
    recon <- a$reconstructed %||% list()
    hits <- vapply(recon, function(r) {
      isTRUE(tryCatch(is_real(r$variable, as.numeric(r$value)), error = function(e) FALSE))
    }, logical(1))
    a$reconstructed <- recon[hits]
    a$verified_count <- sum(hits)
    a
  })
}
