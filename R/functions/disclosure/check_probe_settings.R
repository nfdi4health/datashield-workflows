# Validates and fills in defaults for config/disclosure-probe.yml (merged
# per repository). Stops early on a config that can't drive a run.
check_probe_settings <- function(settings) {
  settings <- settings %||% list()
  settings$privacy_levels <- settings$privacy_levels %||% c("permissive", "banana", "avocado", "non-permissive")
  if (is.null(settings$toolbox) || length(unlist(settings$toolbox$always)) == 0) {
    stop("config/disclosure-probe.yml: toolbox.always must list at least dsBase.", call. = FALSE)
  }
  settings$client_suffix <- settings$client_suffix %||% "Client"
  settings$metrics <- settings$metrics %||% list()
  settings$metrics$exact_tolerance <- settings$metrics$exact_tolerance %||% 1e-8
  settings$metrics$correlation_min <- settings$metrics$correlation_min %||% 0.95
  settings$budget <- settings$budget %||% list()
  settings$agent <- settings$agent %||% list()
  settings$data <- settings$data %||% list(source = "cnsim")
  settings$findings <- settings$findings %||% list(repo = "")
  if (length(settings$strategies %||% list()) == 0) {
    stop("config/disclosure-probe.yml: strategies must list at least one attack family.", call. = FALSE)
  }
  settings
}
