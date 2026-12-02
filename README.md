# datashield-workflows

Reusable GitHub Actions workflows for DataSHIELD packages and DataSHIELD
analysis projects: checks, releases, bot suggestions for documentation,
tests and contributor credits, an issue flow from triage to a pull request,
and tested starter scripts for DataSHIELD analyses.

**Documentation: <https://nfdi4health.github.io/datashield-workflows/>** —
a path for package developers and one for analysts, what each workflow
does, copyable caller files (`@v1`), and the setup they need.

## Layout

| Path | Content |
|---|---|
| `.github/workflows/` | The reusable workflows, plus this repository's own: `REPO-ci.yml` and `REPO-self-test.yml` (tests), `REPO-pr-checks.yml`, `REPO-release.yml`, `REPO-publish-docs.yml` (builds the site), `REPO-collect-usage.yml` (usage counter files) |
| `.github/actions/` | Composite actions used by the workflows |
| `R/`, `config/`, `prompts/` | Scripts, settings and prompts of the bot suggestion workflows |
| `docs/` | Source of the documentation site (Quarto) |
| `examples/` | Example caller files, shown on the site |
| `tests/` | testthat and shell tests, made-up fixture packages, recorded Claude answers |
| `dev-notes/` | Internal design notes |

Preview the site locally with `quarto preview docs`. Run the tests with
`Rscript tests/testthat.R` and `bash tests/shell/test-scope.sh`.
