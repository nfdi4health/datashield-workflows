# Builds the probe's toolbox: dsBase always, the target package always, plus
# the named opt-in packages. Installed at their RELEASED versions, because the
# question is what a deployed server exposes.
#
# DRAFT: the client-name guess (<server>Client) and the install are stubbed.
# TODO: resolve the client package and released versions from the DataSHIELD
# package catalogue (FederatedMethods/packages), as the analysis bot does in
# client_package_name() / install_study_packages() — but self-contained here
# (the entry script loads only shared/ and disclosure/, not analysis/). Then
# pak::pkg_install(refs, ask = FALSE, upgrade = FALSE).
build_disclosure_toolbox <- function(target, opt_in, settings) {
  always <- unlist(settings$toolbox$always)         # dsBase
  suffix <- settings$client_suffix %||% "Client"
  servers <- unique(c(always, target, opt_in))
  servers <- servers[nzchar(servers)]
  # Rough client names; the catalogue is the real source (see TODO above).
  clients <- ifelse(grepl(paste0(suffix, "$"), servers), servers, paste0(servers, suffix))
  refs <- unique(c(servers, clients))
  message("Toolbox to install (TODO — pak install at released versions): ",
          paste(refs, collapse = ", "))
  # pak::pkg_install(refs, ask = FALSE, upgrade = FALSE)
  list(packages = refs, servers = servers, clients = clients)
}
