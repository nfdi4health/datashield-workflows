test_that("packages in not_for_dslite are left out with a note", {
  texts <- list(notes = list(
    package_missing_on_studies = "{{PACKAGE}} missing on {{STUDIES}}",
    package_versions_differ = "{{PACKAGE}} {{VERSIONS}} {{LOWEST}}",
    package_not_for_dslite = "{{PACKAGE}} not for DSLite"
  ))
  plan <- list(studies = list(
    list(server = "s1", packages = list(dsBase = "6.3.5", resourcer = "1.5.2")),
    list(server = "s2", packages = list(dsBase = "6.3.5", resourcer = "1.5.2"))
  ))
  out <- usable_server_packages(plan, texts, "resourcer")
  expect_equal(out$packages$package, "dsBase")
  expect_equal(out$notes, "resourcer not for DSLite")
  expect_equal(usable_server_packages(plan, texts)$packages$package, c("dsBase", "resourcer"))
})

test_that("the default settings name resourcer", {
  settings <- yaml::read_yaml(test_path("../../config/analysis-suggest.yml"))
  expect_true("resourcer" %in% unlist(settings$not_for_dslite))
})
