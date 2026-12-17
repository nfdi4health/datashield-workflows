## [1.3.0](https://github.com/nfdi4health/datashield-workflows/compare/v1.2.1...v1.3.0) (2026-12-17)

### Features

* a pair run's pull requests say how to install both branches ([5be98d2](https://github.com/nfdi4health/datashield-workflows/commit/5be98d2c940a5a003721d2d049e9825219bf27b4))
* the implementer changes a client and its server package in one run ([f0fd76b](https://github.com/nfdi4health/datashield-workflows/commit/f0fd76b2e817962dc8ee793953e2fc191e2f0dd7))
* the R CMD check can replace a dependency with another version ([65f4f18](https://github.com/nfdi4health/datashield-workflows/commit/65f4f18983065a6b879a45cca85fd7dd01635e0d))

### Bug Fixes

* a pair run's pull requests ask for the server's merge first, not its release ([42c2acb](https://github.com/nfdi4health/datashield-workflows/commit/42c2acbea301b5d94e654454655c355d3a97fbdc))

## [1.2.1](https://github.com/nfdi4health/datashield-workflows/compare/v1.2.0...v1.2.1) (2026-12-15)

### Bug Fixes

* the naming rules no longer require [@author](https://github.com/author) ([935ffab](https://github.com/nfdi4health/datashield-workflows/commit/935ffabe8ed4b1064308975ce626b1b4bdc6dfb1))

## [1.2.0](https://github.com/nfdi4health/datashield-workflows/compare/v1.1.0...v1.2.0) (2026-12-15)

### Features

* let the merge workflow merge with a personal access token ([9e310ce](https://github.com/nfdi4health/datashield-workflows/commit/9e310ce77060954bbc47c339b422f704f5e233f0))
* let the merge workflow merge with the App ([b3c834f](https://github.com/nfdi4health/datashield-workflows/commit/b3c834f4c6e664e605eec68c76e031f5e5a9bd9b))
* update dev after a release without a merge ([79768f3](https://github.com/nfdi4health/datashield-workflows/commit/79768f318cb152e06e12d07a91ce39e555041b1e))

## [1.1.0](https://github.com/nfdi4health/datashield-workflows/compare/v1.0.1...v1.1.0) (2026-12-15)

### Features

* pass pak references in extra-r-packages on unchanged ([7b48682](https://github.com/nfdi4health/datashield-workflows/commit/7b4868284b2fcc2b0d7f66f786ae28d66bc91d21))

### Bug Fixes

* format extra-r-packages with bash on Windows runners too ([45b18e3](https://github.com/nfdi4health/datashield-workflows/commit/45b18e3eca05f7b848e60a440095f25c1985b829))

## [1.0.1](https://github.com/nfdi4health/datashield-workflows/compare/v1.0.0...v1.0.1) (2026-12-03)

### Bug Fixes

* outcome record also when the bot PR's base branch is gone ([60eedd0](https://github.com/nfdi4health/datashield-workflows/commit/60eedd0d2e123a742017a71ccee88cd12284d708)), closes [#131](https://github.com/nfdi4health/datashield-workflows/issues/131) [#132](https://github.com/nfdi4health/datashield-workflows/issues/132) [#75](https://github.com/nfdi4health/datashield-workflows/issues/75) [#77](https://github.com/nfdi4health/datashield-workflows/issues/77) [#78](https://github.com/nfdi4health/datashield-workflows/issues/78)

## 1.0.0 (2026-12-02)

### ⚠ BREAKING CHANGES

* datashield-analysis-suggest.yml no longer has the input
max-tokens; a caller passing it fails at the start. The agent takes no
token limit; the engine calls uses the profile's max_tokens.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* agent.model and agent.effort in a project's
config/analysis-suggest.yml are no longer used (a note in the log says
so); set the workflow inputs model and effort instead.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* callers must rename these inputs/secrets:
issue-label-check.yml: label -> approval-label.
implement-issue.yml: label-proceed -> approval-label, label-in-progress ->
in-progress-label, label-completed -> completed-label, label-failed ->
failed-label, label-needs-input -> needs-input-label, label-suspicious ->
suspicious-label, label-triaged -> triaged-label, triage-author ->
triage-authors.
merge-pull-request.yml: pr_number -> pr-number.
create-issue.yml: pr_author -> pr-author, run_url -> run-url,
extra_assignees -> extra-assignees.
r-cmd-check.yml: secret CODECOV_TOKEN -> codecov-token (the caller's own
repository secret keeps its name: codecov-token: ${{ secrets.CODECOV_TOKEN }}).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* a caller of package-release.yml that doesn't set dry-run
no longer releases; set `dry-run: false` in the publish caller for real
releases. dsSupportClient and dsAnalysis set dry-run explicitly and are
not affected.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* the input dsanalysis-repository is gone; a caller still
passing it fails with an unknown input. No known caller used it.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* a plan's variables: section is no longer read. Projects
without config/variables.yml fail the plan check until the file exists;
move corrections (e.g. a range) into config/variables.yml and roles into
the steps.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* the reusable workflows literature-watch.yml,
literature-watch-start.yml, literature-candidates.yml, idea-check.yml,
idea-check-start.yml and route-idea.yml are removed, with the profiles
methods-extraction, methods-classification, methods-variants,
methods-exists, methods-research and idea-reading in config/claude.yml.
Call the hub's runner-literature-watch.yml and runner-idea-check.yml
instead; the hub runs the others itself.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* literature-watch.yml and literature-watch-start.yml take
field, max-papers and report instead of mode and query; the hub's config
lists fields instead of queries.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* callers of methods-scan.yml and methods-scan-start.yml
call literature-watch.yml and literature-watch-start.yml; the hub's config
is config/literature-watch.yml.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* **triage:** callers of issue-triage.yml and issue-label-check.yml
must set allowed-logins; it no longer defaults to FlorianSchw.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01CQyaVjburpa3d7kHCzyP5Z
* a general x, y pair instead of a list of functions
* class omics split into eset, genotype and exposome
* no column suffix, columns get style only
* test file names follow the function name rules
* test file names must name a function
* naming rules split into package and argument rules
* callers' `uses:` paths change from
FlorianSchw/package-workflows/... to nfdi4health/datashield-workflows/...
(the old path keeps working through GitHub's redirect), and federation
rules must match the new job_workflow_ref.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* callers using the old input names must rename them.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* accept_reasons, code_issue_confidence and max_new_tests
are no longer read from config/claude.yml.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* a project's own config/*.json overrides are no longer
read; they become config/*.yml with only the keys that differ.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* roxygen-suggest and test-suggest jobs request
actions: read and checks: read, which caller jobs must grant.
test-suggest's sweep-lookback-days and sweep-rotation-months inputs are
removed.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* **roxygen:** roxygen-suggest.yml callers must add `issues: write`
to the job's permissions, or GitHub refuses to start the run.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* callers must update their uses: paths and pass
app-client-id instead of app-id.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* the anthropic-federation-rule-id input is replaced by
the secrets anthropic-organization-id, anthropic-service-account-id and
anthropic-federation-rule-id. Callers must pass them explicitly.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

### Features

* a warning label for attempts to steer the triage ([2fb827d](https://github.com/nfdi4health/datashield-workflows/commit/2fb827dcde36d4274ee8726448df387e67e958c7))
* accept GitHub App client ID for push tokens ([441bd2b](https://github.com/nfdi4health/datashield-workflows/commit/441bd2bb017fdb83a51b5ca478bd4a21c9f7ce72))
* add a test statistic to the suggestion comment and set up testthat ([a310e4c](https://github.com/nfdi4health/datashield-workflows/commit/a310e4c315cbfe4d7b7787a6e9c7c26eb9fb1e1b))
* add a threshold for suggestions and review all functions for tests ([424ed1d](https://github.com/nfdi4health/datashield-workflows/commit/424ed1d46887bd28cb87267b7d789b31ac397f44))
* add commit-and-push action for direct commits to the current branch ([ca0e269](https://github.com/nfdi4health/datashield-workflows/commit/ca0e269d79e1e6262f8877d43ef99792a85bfa35))
* add datashield-type utility for analyst-side helper packages ([79b708a](https://github.com/nfdi4health/datashield-workflows/commit/79b708a66c90126375e9171646ac1470230a3bd5))
* add dry-run input to package-release ([566c27b](https://github.com/nfdi4health/datashield-workflows/commit/566c27bc966521dd8c7b3abec6983c4a3df69aba))
* add reusable workflow keepalive ([db0ae23](https://github.com/nfdi4health/datashield-workflows/commit/db0ae233905cea801975e0fc46c92902a53d1e57))
* add test-coverage-suggest workflow ([f9e08ca](https://github.com/nfdi4health/datashield-workflows/commit/f9e08ca1f0802184da386f20e33d4432469ef5db))
* add workflow-graphs workflow drawing Mermaid diagrams of a repo's workflows ([aa3c5da](https://github.com/nfdi4health/datashield-workflows/commit/aa3c5dad38ab25b69a96c423812f39eeddad7011))
* adding a reusable workflow for checking correct head branch ([f53294d](https://github.com/nfdi4health/datashield-workflows/commit/f53294d76b2fd91a864f651c2a51d587f1cdc8ea))
* adding another layer of rulesets that will be specific to package repos ([8369309](https://github.com/nfdi4health/datashield-workflows/commit/836930991b24833bdc52e1cf502e21b336afc9c3))
* adding arguments to the package-release workflow ([8d11341](https://github.com/nfdi4health/datashield-workflows/commit/8d11341e9821530894878883aa1221e885701433))
* adding bypass actor for release-workflow ([08e8d8b](https://github.com/nfdi4health/datashield-workflows/commit/08e8d8b01c3189768d1b7eaad89cb805cf5994bd))
* adding check run as a requirement for pull-request to be merged ([2b59913](https://github.com/nfdi4health/datashield-workflows/commit/2b5991318a7f8a39d9aa54b4e02bdd3f3009f1b2))
* adding comments to the dev PR when a bot makes suggestion in a branch ([96b3ac8](https://github.com/nfdi4health/datashield-workflows/commit/96b3ac878c6e5224e54205725c78d9047c95efd6))
* adding commitlint reusable workflows ([f28b010](https://github.com/nfdi4health/datashield-workflows/commit/f28b0104b0a844407572bcb2cbe2c9d237e04e87))
* adding creating short-lived tokens from GitHub App ([191eee2](https://github.com/nfdi4health/datashield-workflows/commit/191eee21bc3a6fae044e51f0caaddb64e58c564f))
* adding initial instructions for roxygen2 metadata headers ([0f63ffb](https://github.com/nfdi4health/datashield-workflows/commit/0f63ffbae021955ee94af550af9e487284b6fe0d))
* adding PR input so that comment to opened dev PR can be made if there is a bot suggestion ([b926345](https://github.com/nfdi4health/datashield-workflows/commit/b92634526974d4dee5e6404b03ca79e05821f2b7))
* adding required status checks for dev branch to check that commitlint is passed ([dc7c37d](https://github.com/nfdi4health/datashield-workflows/commit/dc7c37dca2b9016e847ed21880a437be228fbda0))
* adding reusable ci workflow for checking whether authors are named in the DESCRIPTION file ([06f99dc](https://github.com/nfdi4health/datashield-workflows/commit/06f99dc0c36e2278aa5e4caad18c5ef3e6095192))
* adding script incl prompt to properly ask claude on the roxygen metadata ([c335b33](https://github.com/nfdi4health/datashield-workflows/commit/c335b33ec69ca35858d6c6524d76b16266aeb1e7))
* adding specific rule for packages with confirmed context structure ([bc22154](https://github.com/nfdi4health/datashield-workflows/commit/bc22154c29ba3242419ee14963f0022804c916b4))
* adding specifications of Demo Obiba Opal DataSHIELD datasets that are sandboxed ([9f55d2f](https://github.com/nfdi4health/datashield-workflows/commit/9f55d2f39127f5dcd4cf54f46fa7781c9d9e3a0a))
* also adding the requirement of a check to the main branch ([5dcab31](https://github.com/nfdi4health/datashield-workflows/commit/5dcab31316df9f6ebf047b3d5e45f221299c96b0))
* analysis report says what happens to the bot branch ([fd64c58](https://github.com/nfdi4health/datashield-workflows/commit/fd64c58ba193330604a6e971f5ffd9fc99dd1db9))
* analysis report without the request for the data owners ([cd0dbf4](https://github.com/nfdi4health/datashield-workflows/commit/cd0dbf49a3e0f21e026ee4e8d8cfd984e22f3f90))
* **analysis:** check the merged settings before the run ([97b6763](https://github.com/nfdi4health/datashield-workflows/commit/97b6763cc905cc5fd8749d906f020515face3f03))
* **analysis:** clean-code rules and checks against unnecessary code ([70a989b](https://github.com/nfdi4health/datashield-workflows/commit/70a989b9b7cc11b6f93455acdd9ef4b1e2fbccfb))
* **analysis:** draft the scripts with Claude Code as an agent ([448476a](https://github.com/nfdi4health/datashield-workflows/commit/448476a4068c21949945fcbd470e2f514c936397))
* **analysis:** function catalogue and package status filter ([545cfdb](https://github.com/nfdi4health/datashield-workflows/commit/545cfdb706a56244b74984c304bfae11cf8605cb))
* **analysis:** functions DSLite can't run are skipped in the test run, not failed ([365ee08](https://github.com/nfdi4health/datashield-workflows/commit/365ee08abddc88e2a7ec5490b75bf464249a4559))
* **analysis:** link missing functions to open requests ([b7ee156](https://github.com/nfdi4health/datashield-workflows/commit/b7ee156377f1f4a323206ab3214a0846d3378dfb))
* **analysis:** mock-data folder and studies per step in the plan ([c70658d](https://github.com/nfdi4health/datashield-workflows/commit/c70658dbc6b129b2daf5949a0fe9afc2092e8b0c))
* **analysis:** read the variables from config/variables.yml ([304e26f](https://github.com/nfdi4health/datashield-workflows/commit/304e26fbc3ac411fdeb740d6bb8ec25ca209c1db))
* anonymous usage counting for the Claude-assisted workflows and authors ([e3b7702](https://github.com/nfdi4health/datashield-workflows/commit/e3b770262e0e3c7eb030a2fb07100b9d2ff667c6))
* ask for a triage with the bot-triage label ([4689d0b](https://github.com/nfdi4health/datashield-workflows/commit/4689d0b2ec1883c9ceb10b6c9b4475935333d647))
* candidates in two lists, most used and on the rise ([dad126d](https://github.com/nfdi4health/datashield-workflows/commit/dad126dd6284c8bcf9d30804e4610ddb03a06ed1))
* check new hub issues against the DataSHIELD functions ([0f61345](https://github.com/nfdi4health/datashield-workflows/commit/0f613456cabc55ea78fcf1b76137fc1fae4e636d))
* choose bot suggestions by checkbox (engine, not wired to a workflow yet) ([c89f7b9](https://github.com/nfdi4health/datashield-workflows/commit/c89f7b977b2cb9f60d51dc3b362f3a41c4842f94))
* Claude subscription as a second way to run the roxygen and test bots ([6667e71](https://github.com/nfdi4health/datashield-workflows/commit/6667e719d29b127e1e3e7d63628a379a78030c80))
* cleaning up bot suggestion branches ([98f4cd9](https://github.com/nfdi4health/datashield-workflows/commit/98f4cd97d84f4f5c5e94d65055ee906131e08d4b))
* **cleanup:** delete agent-suggest/ branches too, also in this repository ([d9eca16](https://github.com/nfdi4health/datashield-workflows/commit/d9eca16c5000e75f277b8311dcbf5d7b52054b57))
* clearer workflow graphs with summary table, per-situation diagrams and outcomes ([427f71d](https://github.com/nfdi4health/datashield-workflows/commit/427f71d0a00ca7f9e2c8a088063fd78172ac3156))
* close issues with the release that ships their fix ([6c28b16](https://github.com/nfdi4health/datashield-workflows/commit/6c28b166301cc766d74d339e7ffc26528e828311)), closes [#n](https://github.com/nfdi4health/datashield-workflows/issues/n) [#n](https://github.com/nfdi4health/datashield-workflows/issues/n) [#n](https://github.com/nfdi4health/datashield-workflows/issues/n) [#n](https://github.com/nfdi4health/datashield-workflows/issues/n)
* config/suggestion-policy.yml for the bots' rules (D) ([71bdf31](https://github.com/nfdi4health/datashield-workflows/commit/71bdf310e2040c89de8385f5b48e9b4725b675f2))
* configurable, more compact roxygen report layout ([512e436](https://github.com/nfdi4health/datashield-workflows/commit/512e4364431c15a2fc70420bb82da20a0dfd6c1f))
* count the implementer's runs ([4edcffa](https://github.com/nfdi4health/datashield-workflows/commit/4edcffa0933e286199f7a76b07624c6655aa3119))
* CRAN waiting-time check and CRAN submission workflows ([0f110c2](https://github.com/nfdi4health/datashield-workflows/commit/0f110c2a1f13a85708d30f62099b11a36d1dce04))
* cran-hotfix label after a failed CRAN waiting-time check ([2f0e470](https://github.com/nfdi4health/datashield-workflows/commit/2f0e4701c35353e3089013e2726f75cab8e09741))
* cran-incoming input for r-cmd-check ([3fedcb8](https://github.com/nfdi4health/datashield-workflows/commit/3fedcb888c2f127d87b090202079f219edaf41f3))
* creating an action for resolving GitHub App token generation requests centrally so it can be re-used ([65f5104](https://github.com/nfdi4health/datashield-workflows/commit/65f5104652b195c387380583179308df98ea38ee))
* creating branch-protection rulesets for packages ([bf48973](https://github.com/nfdi4health/datashield-workflows/commit/bf48973b3c7a3b7c0cc1a0e9df79b4c04c42a7b7))
* credit contributors as aut or ctb by what they changed ([6d4649a](https://github.com/nfdi4health/datashield-workflows/commit/6d4649a130da841e40be3389fb737b4bd65234aa))
* DataSHIELD argument naming check and apply workflows ([7cf9cab](https://github.com/nfdi4health/datashield-workflows/commit/7cf9cab37c7fa05dd6bf79c0bf4fc9bef8fdfb76))
* datashield-analysis-suggest workflow (stage 1) ([ac01127](https://github.com/nfdi4health/datashield-workflows/commit/ac011272c2007313265cb20946e06f53d37facca))
* declare the studies' server packages once in the analysis plan ([728c691](https://github.com/nfdi4health/datashield-workflows/commit/728c69111b0965f2514b01a47ef31b2ebb4053cc))
* draft-release and release-comments inputs for package-release.yml ([ddf2513](https://github.com/nfdi4health/datashield-workflows/commit/ddf2513cd0bf49a6b9a6fb9ed329b9640a153f4e))
* explain roxygen changes in the PR and keep untagged titles ([ec66d53](https://github.com/nfdi4health/datashield-workflows/commit/ec66d53aa78012a0af7c83e22b7926e3ca8f580a)), closes [#25](https://github.com/nfdi4health/datashield-workflows/issues/25)
* full-review PR titles instead of "Monthly … sweep" ([c659378](https://github.com/nfdi4health/datashield-workflows/commit/c65937855fa5db29aae2e6806726ba2b07566b6f))
* give Claude the test setup files and a summary of the test data ([a947bb1](https://github.com/nfdi4health/datashield-workflows/commit/a947bb112b52586db59331ce4afa2064de8373aa))
* group the test report per test file, styled like the roxygen report ([a383843](https://github.com/nfdi4health/datashield-workflows/commit/a383843c018c863e08b68564ed2c3e2dda907a49))
* high-level workflow graphs with spaced situation diagrams, no PR preview ([e3b3114](https://github.com/nfdi4health/datashield-workflows/commit/e3b311461b59aa8aca5e09ff334434b94078b208))
* idea check marks hand-written ideas the literature watch knows ([3b0858b](https://github.com/nfdi4health/datashield-workflows/commit/3b0858b03718b6c0a480b21c9f93abe40a4d5e23))
* **implementer:** branch settings, issue types, open-pull-request, Affects line ([3b9167d](https://github.com/nfdi4health/datashield-workflows/commit/3b9167d157c10f4202f14eb7bd423f7117e85936))
* **implementer:** disclosure deviations go back to the writer ([5f68a67](https://github.com/nfdi4health/datashield-workflows/commit/5f68a6781b1c1989b8f00bdc1cc77cc55db94023))
* **implementer:** documentation step at the end; bots skip the implementer's branches ([2c1a960](https://github.com/nfdi4health/datashield-workflows/commit/2c1a9609e583f86dc92dc5a880f8c9269c6488bb))
* **implementer:** layout lints without a .lintr and the r-code-style skill ([b6761ca](https://github.com/nfdi4health/datashield-workflows/commit/b6761caa3822d91e3bc0c3e9318036eae84eb4d5))
* **implementer:** lint the changed lines and sharpen the reviewer's scope ([a4ed523](https://github.com/nfdi4health/datashield-workflows/commit/a4ed52380d05c8b59111481bd045f54a4695a58b))
* **implementer:** reusable implementer, timer, log and runner start ([b140a99](https://github.com/nfdi4health/datashield-workflows/commit/b140a99cbcf4a19ff1a780757fd167fa09afda0d))
* **implementer:** tests from the spec before the writer, and follow-ups ([d3e7a19](https://github.com/nfdi4health/datashield-workflows/commit/d3e7a198cd9c3611fe04c18f424d77360373fbb6))
* input renames for v1 (B) ([8a71851](https://github.com/nfdi4health/datashield-workflows/commit/8a71851ed800a70a4a43766fe158da459ba1e3fb))
* **issue-triage:** bot-triaged label and a disclosure section for DataSHIELD ideas ([69d38c2](https://github.com/nfdi4health/datashield-workflows/commit/69d38c2d759725b5de39f0998c25b6efed536837))
* **issue-triage:** one triage only for issues marked bot-suspicious ([ec45555](https://github.com/nfdi4health/datashield-workflows/commit/ec45555c4da6b3a4f861c23b167a5c7a3d879483))
* **issue-triage:** triage the suggestion bots' issues ([c1677ef](https://github.com/nfdi4health/datashield-workflows/commit/c1677ef052ea89eba4fe5150cc1afe008e103c31)), closes [#26](https://github.com/nfdi4health/datashield-workflows/issues/26)
* keep all roxygen findings in the suggestion PR, statistic in the link comment ([3c2f2a4](https://github.com/nfdi4health/datashield-workflows/commit/3c2f2a43e0da1894296127f59496a6a3e5d3c255))
* keep the group open whose checkbox was just changed ([fba337e](https://github.com/nfdi4health/datashield-workflows/commit/fba337e65fe544e74b1c1eac93b3faa22749e014))
* licence rule; method types in the package rules ([1d08731](https://github.com/nfdi4health/datashield-workflows/commit/1d08731dd48921c5085cea0e5b75d319ad7b856f))
* literature watch backfill and monthly runs, data on the hub's data branch ([8968987](https://github.com/nfdi4health/datashield-workflows/commit/896898728209b768068aeafc39f444f8a6a93e4e))
* literature watch candidates with research and a decision PR ([52bd3bb](https://github.com/nfdi4health/datashield-workflows/commit/52bd3bb48f79aa2484a2a271be6bc29ae24b800b))
* literature watch vocabulary and "Exists in DataSHIELD?" ([c96b1c9](https://github.com/nfdi4health/datashield-workflows/commit/c96b1c9a9ac78af4dcb651b60e306fa18f7dcf6a))
* literature watch writes its report to the data branch ([0df7741](https://github.com/nfdi4health/datashield-workflows/commit/0df7741bd88c9feb6830705799eaeca0fc35b48a))
* log tool calls Claude Code's permission rules refused ([4406307](https://github.com/nfdi4health/datashield-workflows/commit/44063074db532e7b46cc022a31dc7bc0cab0d991))
* lower Claude costs: usage log, prompt cache for multi-file test runs, shorter roxygen answers ([f5de29d](https://github.com/nfdi4health/datashield-workflows/commit/f5de29d0088c57efbb8678e6aad5c73d2a43ef68))
* model and max-tokens inputs for every Claude-assisted workflow ([a167519](https://github.com/nfdi4health/datashield-workflows/commit/a1675193b52c7264929413281d30a9a9a4f2da45))
* more required roxygen tags, examples for client functions ([cb41a3f](https://github.com/nfdi4health/datashield-workflows/commit/cb41a3f2ee2bb69ec9805dddde3f53c388009a53))
* name the release of datashield-workflows in every bot output ([2e5ce83](https://github.com/nfdi4health/datashield-workflows/commit/2e5ce83eda5f693c74e8479b05c36ef0f23b4de6))
* name the suggestion kind and files in the link comment ([4668efb](https://github.com/nfdi4health/datashield-workflows/commit/4668efb4bc30da28932e59c1dea115ef9a8f0b13))
* naming check reports function files, roxygen tags, required files ([3cf0559](https://github.com/nfdi4health/datashield-workflows/commit/3cf055937cbcbea54f448883010c77220f9db8e2))
* naming check reports package names, server methods and pairing ([31e79f9](https://github.com/nfdi4health/datashield-workflows/commit/31e79f90968ae26dea64a6badac1844135a816f6))
* one merged report per roxygen bot PR, possible bugs with a verdict ([4956c6b](https://github.com/nfdi4health/datashield-workflows/commit/4956c6bc8c0921139f8c2db1eb9285e460fa9641))
* one merged report per test bot PR; code-issue-confidence "none" ([3ec8b43](https://github.com/nfdi4health/datashield-workflows/commit/3ec8b43d718bc3d6efef455431e268cf4cb657fc))
* one post per function and run in the test bot's bug issue ([e4264c2](https://github.com/nfdi4health/datashield-workflows/commit/e4264c2915f759ad447d2a0000ea6b25f6b3379e)), closes [#42](https://github.com/nfdi4health/datashield-workflows/issues/42)
* one rule for bug issues in the roxygen and test bots, input bug-issue-min-confidence ([eb72b01](https://github.com/nfdi4health/datashield-workflows/commit/eb72b018bd4c207cef7dcd19bfa711e26f902341))
* outcome record when a roxygen or test bot PR closes ([74c3ddd](https://github.com/nfdi4health/datashield-workflows/commit/74c3ddd55a3ece81e2482972c5a6a39b4f144095))
* outsourcing datashield-role-guidance ([55f8de6](https://github.com/nfdi4health/datashield-workflows/commit/55f8de6e95611e2aedd7ae4c04e5c49a1c716a60))
* outsourcing the actual prompt that includes placeholders which will be fillen ([d8d7ddc](https://github.com/nfdi4health/datashield-workflows/commit/d8d7ddc451a184c1cd3c6fd9ab122fae15958cb3))
* package-release.yml is a dry run by default ([eba2b64](https://github.com/nfdi4health/datashield-workflows/commit/eba2b647a60f7de2cdbbad365e894a3486ab6689))
* pass Anthropic WIF IDs as caller secrets ([b46cbb9](https://github.com/nfdi4health/datashield-workflows/commit/b46cbb917d469f79edd87768b804507662a32446))
* per-call model, max-tokens and effort inputs ([0fd3404](https://github.com/nfdi4health/datashield-workflows/commit/0fd34045a7523b07cb827f692dcf7a06cbf34b1f))
* possible bugs in the test report, no duplicate issues, accept-reasons input ([ca2bd96](https://github.com/nfdi4health/datashield-workflows/commit/ca2bd96dbf5ec661f8ae9a0b687c21e8ef0d1d7c))
* provenance line in the bots' reports ([83b069d](https://github.com/nfdi4health/datashield-workflows/commit/83b069db7601b67f12342d2bd97f5b427d03a26a))
* push runs and "new since the last run" for the suggestion workflows ([ad55f33](https://github.com/nfdi4health/datashield-workflows/commit/ad55f3372f0e88ae900a973579fba7508da8e746))
* **r-cmd-check:** as-cran input for the check before a CRAN submission ([51a361c](https://github.com/nfdi4health/datashield-workflows/commit/51a361ceb982811c2edb787f0c0761a5014a20ff))
* release trigger workflow ([ec8ca43](https://github.com/nfdi4health/datashield-workflows/commit/ec8ca43708edcc30fb63c3619beb2cb576e71b02))
* release-branch input for package-release.yml ([c19fc0e](https://github.com/nfdi4health/datashield-workflows/commit/c19fc0e85a68443dcbe4df37c370dcc20283350f))
* **release:** write the release notes into NEWS.md ([d9a2988](https://github.com/nfdi4health/datashield-workflows/commit/d9a29887589aeddd39f4cf7d0295d708a083517e))
* removing parse_r_file function from main script ([53f6187](https://github.com/nfdi4health/datashield-workflows/commit/53f61875d76ae0f945604b20783be96f31d83c30))
* rename the researcher's scan to the literature watch, monthly data and report ([caae2bf](https://github.com/nfdi4health/datashield-workflows/commit/caae2bff36b0bb1ed03f2e247f069cf5543f14f1))
* report possible code bugs and group the roxygen PR description ([198c6f6](https://github.com/nfdi4health/datashield-workflows/commit/198c6f67bc9dd477849cd7e2c8f253982f0a8499))
* report sweep test failures and make sweeps re-runnable ([b63fb4b](https://github.com/nfdi4health/datashield-workflows/commit/b63fb4b8b1ba97fd9337d3c1686d2f2d858d48de))
* required DESCRIPTION fields in the package rules ([5844b9d](https://github.com/nfdi4health/datashield-workflows/commit/5844b9d8dab2d599ba508c45b8f5bb694dcc6ce6))
* retry temporary API failures and warn about failed Claude calls ([df3bd8d](https://github.com/nfdi4health/datashield-workflows/commit/df3bd8d2a0e17355da38a32166e7de8b5eaba2d9))
* reusable check of the issue approval label ([e1115a1](https://github.com/nfdi4health/datashield-workflows/commit/e1115a1d951a873486edee39c8d9368e8653e3fe))
* reusable first look at new issues ([d2f971a](https://github.com/nfdi4health/datashield-workflows/commit/d2f971aa450fb32b898301b9784ce4f3a4aab400))
* reusable issue workflow + initial md template ([0cc79c0](https://github.com/nfdi4health/datashield-workflows/commit/0cc79c0b441cffa2b50706298731dbbc92ff7a9b))
* reusable merge PR workflow ([ce4deab](https://github.com/nfdi4health/datashield-workflows/commit/ce4deabbbbdb0e65bc11df3ad844e52881c90577))
* reusable R CMD Check workflow with codecov optionality ([f1c4a6a](https://github.com/nfdi4health/datashield-workflows/commit/f1c4a6a5dacb8014702d55fb6afa9ee6a65d9bea))
* reusable workflow for claude roxygen suggestions ([b37fd11](https://github.com/nfdi4health/datashield-workflows/commit/b37fd1153d74db069ac91443cfea2c3bc9633f2d))
* reusable workflow for package releases ([5e883a3](https://github.com/nfdi4health/datashield-workflows/commit/5e883a3572dd584695c27dde535fbcbd43f4538f))
* review existing tests, stronger model and scoped sweeps for test suggestions ([8f1ca96](https://github.com/nfdi4health/datashield-workflows/commit/8f1ca967ca2599111d961e1667032195c7422aea))
* review only what changed since the last review; analysis step by step ([1b21bbe](https://github.com/nfdi4health/datashield-workflows/commit/1b21bbe15673e98ab23ab9050badf09e41f687b4))
* route-idea can open the copies with a route-token ([4f66153](https://github.com/nfdi4health/datashield-workflows/commit/4f66153ca3c3d5dd072d8e7311e7b50650e4beb1))
* route-idea creates the route labels in the hub ([7e92b83](https://github.com/nfdi4health/datashield-workflows/commit/7e92b83afb0d372d46f72b009d6233ec901d66ea))
* route-idea reads the routes from the hub's config/routes.yml ([9fbe324](https://github.com/nfdi4health/datashield-workflows/commit/9fbe324fc77a0d320c45f392754d6a793af79af2))
* route-idea reports the copies' state back to the hub ([9d6b2a5](https://github.com/nfdi4health/datashield-workflows/commit/9d6b2a595c3107bf5d5575fcab41a36d62ef95a9))
* routed copies carry the hub's idea check ([0fb2d06](https://github.com/nfdi4health/datashield-workflows/commit/0fb2d06b03b4f8232c9f25f470d351f8e1044732))
* roxygen prompt reads the reason meanings from the policy file ([2a87aa2](https://github.com/nfdi4health/datashield-workflows/commit/2a87aa24345f0d326c41dc02103b3b3222676700))
* **roxygen:** possible code bugs from a sweep go to a monthly issue ([9945d64](https://github.com/nfdi4health/datashield-workflows/commit/9945d649396f1720df209030a434ae1e69cb6491))
* run the researcher in the runner, report to the hub as a file ([7597fe8](https://github.com/nfdi4health/datashield-workflows/commit/7597fe8221a16ee5f8d088dbea48e36effa29c87))
* sandbox probe for the implementer's agent ([de81e10](https://github.com/nfdi4health/datashield-workflows/commit/de81e10e9df7152aa1d86e89035a96b1ca0fc051))
* scan sweep-base instead of the default branch in all mode ([2365fa5](https://github.com/nfdi4health/datashield-workflows/commit/2365fa515e8e42f959d3d5af67943bb555aabd87))
* split contributor names and recognise existing authors ([51e9af2](https://github.com/nfdi4health/datashield-workflows/commit/51e9af2b55bafc7444a19cda5bcfff264eb20ced))
* stop semantic-release comments, labels and issues; read release config from main ([0f7f4ca](https://github.com/nfdi4health/datashield-workflows/commit/0f7f4ca387fa47dca65f57aa8d88afd1a90599ff))
* study-specific-packages for studies whose packages differ ([f5ecc16](https://github.com/nfdi4health/datashield-workflows/commit/f5ecc1648aa81b96d3b9f6bc6e26915e2911b8e2))
* subscription default for organization repositories ([a99868f](https://github.com/nfdi4health/datashield-workflows/commit/a99868f9e246fd43935d286248e4217cbeec4dc1))
* subscription-logins for the analysis bot ([9782206](https://github.com/nfdi4health/datashield-workflows/commit/9782206c2f04740b474d559c51fad03216171e83))
* suggestion-choices workflow applies checkbox choices in bot PRs ([9107a1e](https://github.com/nfdi4health/datashield-workflows/commit/9107a1ec9a204bacaa6bcd7d774b000d2bd53049))
* **suggestions:** skip draft pull requests until they are ready ([deeda6b](https://github.com/nfdi4health/datashield-workflows/commit/deeda6bd56f52ed1ed452da94ded8bec6985b7c3))
* support models without forced tool calls (Opus 5.5) ([4bae882](https://github.com/nfdi4health/datashield-workflows/commit/4bae882425ddf6c988fdda446d41fb57bc9482df))
* take the analysis variables only from config/variables.yml ([7971001](https://github.com/nfdi4health/datashield-workflows/commit/7971001885bdb7a4210eca4a6d7de681bd8bd99b))
* test files are named after the R file, not the function ([253aa49](https://github.com/nfdi4health/datashield-workflows/commit/253aa490f167c8347260d4e0a862166d85bcaeb8))
* test files per category and the dslite-setup input for test suggestions ([070743f](https://github.com/nfdi4health/datashield-workflows/commit/070743f91c1e81b845743ca40e3527aa742333b9))
* the bots review implementer branches, without its own commits ([46bef6d](https://github.com/nfdi4health/datashield-workflows/commit/46bef6d28b47d64ee4c6d6f5febdde1c3c5e48a6))
* the hub of missing functions: routing, the researcher's pilot, gap links ([dc3523d](https://github.com/nfdi4health/datashield-workflows/commit/dc3523d926fe0b1bed9f48fd5ac3b92c4f384a05))
* the implementer removes bot-triaged when it takes an issue ([f38b5f6](https://github.com/nfdi4health/datashield-workflows/commit/f38b5f6f751dc6197a8f066f2eb9b3ebc6bbbf45))
* the literature watch records each method's variant ([73fab90](https://github.com/nfdi4health/datashield-workflows/commit/73fab9070fbca439bab36444416bf13cbcef9a29))
* the plan's planned-packages line records the version tested ([dd7ce85](https://github.com/nfdi4health/datashield-workflows/commit/dd7ce85f53c68947c8b33e6b1df1e801ab1d8877))
* the repository moves to nfdi4health/datashield-workflows ([b51dc5f](https://github.com/nfdi4health/datashield-workflows/commit/b51dc5fc4c501fa4d6dd1463f4c7394562e62d61))
* the triage comment says when text is hidden on the page ([2331e9c](https://github.com/nfdi4health/datashield-workflows/commit/2331e9cba69957a4ff7933ce15847eb6c5a2b268))
* tick a package in the analysis bot's pull request to draft with it ([5f0f442](https://github.com/nfdi4health/datashield-workflows/commit/5f0f4427a0190986b0a4eabe3a30995feacc618f))
* triage on a Claude subscription through the private runner ([f94bed2](https://github.com/nfdi4health/datashield-workflows/commit/f94bed228b5d34292069d58a81b56b0d9ed8e403))
* triage reads answers and objections in comments ([cfd574e](https://github.com/nfdi4health/datashield-workflows/commit/cfd574e73053e7340d5977c4ab530128bf654083))
* triage reads the other open issues' text, within a budget ([b9f1fe3](https://github.com/nfdi4health/datashield-workflows/commit/b9f1fe33cfc019a7d354e09ca125de6aceee68e2))
* triage sets a label per category ([8d01998](https://github.com/nfdi4health/datashield-workflows/commit/8d0199860cab4d90a15b72e674ba6581b624a8ca))
* triage writes a short spec for bugs and ideas ([ea2aa2e](https://github.com/nfdi4health/datashield-workflows/commit/ea2aa2e79e65068650b06f9e9c208406450c3b81))
* **triage:** Affects line, answers to open questions, maintainers' objections ([9cbbc73](https://github.com/nfdi4health/datashield-workflows/commit/9cbbc734783a88c02519f04aa001055a712c795f))
* **triage:** compare reports with the functions' roxygen documentation ([638be10](https://github.com/nfdi4health/datashield-workflows/commit/638be107c369f21523882658f14fdeecaa134494))
* **triage:** read the declared dependencies from DESCRIPTION ([b4521ef](https://github.com/nfdi4health/datashield-workflows/commit/b4521ef77ed717b3df877e020045709bbd013154))
* **triage:** shortlist related issues and read their discussions ([9220b4c](https://github.com/nfdi4health/datashield-workflows/commit/9220b4c1f623552be2da3c1dbefafe6f099d0957))
* usage counts recorded by datashield-kpi-reporting ([943282a](https://github.com/nfdi4health/datashield-workflows/commit/943282ae83f0cde6c88211c297f457f23d59993f))
* variables-file input for the analysis scripts workflow ([9727734](https://github.com/nfdi4health/datashield-workflows/commit/9727734ea5928ef979aac099a6f773c85f011979))
* wait before a box run, collapsed report sections in the analysis bot ([0b9979c](https://github.com/nfdi4health/datashield-workflows/commit/0b9979c85d0d912e7d125c0cb960cc312474d015))
* workflow graphs follow job order, with Events section and clearer boxes ([3c591e2](https://github.com/nfdi4health/datashield-workflows/commit/3c591e288170bc3e52c59f47420fade2e8029bef))
* workflow graphs with conditions, specific outcomes and a stable order ([7e1fb8e](https://github.com/nfdi4health/datashield-workflows/commit/7e1fb8e023f83c19c61a5d503aad3f50ee2dcced))

### Bug Fixes

* "newobj" flex naming and debug ([ae5c12a](https://github.com/nfdi4health/datashield-workflows/commit/ae5c12a20b39056a91e09bfc66e8d6ac87e510d3))
* a deleted file no longer ends the scope script ([a0e21b7](https://github.com/nfdi4health/datashield-workflows/commit/a0e21b7e32d37a184a20077af5d025c283bd83d8))
* a disputed duplicate is checked against the other issue's text ([396b051](https://github.com/nfdi4health/datashield-workflows/commit/396b051910e60a06abbcc2aa0bda95a8575a3e46))
* a method is missing only if no DataSHIELD package of any status offers it ([b4543f5](https://github.com/nfdi4health/datashield-workflows/commit/b4543f5f9c095c2dcb56b118a0ed874725983e7f))
* a package needs a licence, whichever it is ([96b9d36](https://github.com/nfdi4health/datashield-workflows/commit/96b9d365da9fd0a878f19c16118e9b6aa7f458c1))
* a refused Codecov upload without a token only warns ([8f0e381](https://github.com/nfdi4health/datashield-workflows/commit/8f0e381be6ad27c5cb4130921e49007657631640)), closes [#53](https://github.com/nfdi4health/datashield-workflows/issues/53)
* a repeated triage reads the whole conversation ([7bb09ca](https://github.com/nfdi4health/datashield-workflows/commit/7bb09ca6becc1ba446cb1ce731eb5be87b1f369e)), closes [#71](https://github.com/nfdi4health/datashield-workflows/issues/71)
* adding author to list of roxygen tags that should not be touched ([7167e8b](https://github.com/nfdi4health/datashield-workflows/commit/7167e8b96e51142f5bd4ed252212ab74cbb2d8af))
* adding back the creation on the .Renviron file ([679dcd2](https://github.com/nfdi4health/datashield-workflows/commit/679dcd269a6ea570d120c011ae7801635bdacd81))
* adding datashield.errors retrieval for claude ([04a17f3](https://github.com/nfdi4health/datashield-workflows/commit/04a17f38bb51ebb82a001769e141482343f7726d))
* adding git add statement in workflow ([80cc8b7](https://github.com/nfdi4health/datashield-workflows/commit/80cc8b7c732a69434f2263d0bc599ed6ecea1378))
* adding secret options for release trigger ([edb7f56](https://github.com/nfdi4health/datashield-workflows/commit/edb7f5662889ce63b775e04f36b441c039b62823))
* adding some return object check ([b7a8d8a](https://github.com/nfdi4health/datashield-workflows/commit/b7a8d8a99af99f1ec1c36a7606d6d2e9ff433f4e))
* adding stricter rules to analysis-suggest workflow ([241224d](https://github.com/nfdi4health/datashield-workflows/commit/241224d0a80f1362d16faff8ad4a8a3ae5286cde))
* adjusted default oldrel-N R version for checking in R-CMD-Check. ([787475e](https://github.com/nfdi4health/datashield-workflows/commit/787475e1e4231db7e0c325476740053dfb6e04ab))
* adjustment to parse of errors ([061e07a](https://github.com/nfdi4health/datashield-workflows/commit/061e07a46e0245de02289c54fb45693730aa4e7d))
* agents see no GitHub token ([cdcb811](https://github.com/nfdi4health/datashield-workflows/commit/cdcb811cf6d658fbbc609a0ff602e4862464e9d8))
* analysis bot findings from the real test runs ([52e074e](https://github.com/nfdi4health/datashield-workflows/commit/52e074ef7fac4ca42281c97923ebe2665a2d1000))
* **analysis:** give the DSLite connections the real login's name ([20f0503](https://github.com/nfdi4health/datashield-workflows/commit/20f050374efcc39528003de6650c0ef8bce7801b))
* **analysis:** leave damaged marker blocks alone, stabler hashes ([1b6ef61](https://github.com/nfdi4health/datashield-workflows/commit/1b6ef610c1ffc50b051d8a1fbda1254602ef1553))
* **analysis:** quoted versions, comparable versions, run limits ([6b6f29c](https://github.com/nfdi4health/datashield-workflows/commit/6b6f29cf5648ee5adda00a23ad38f1dd65371897))
* **analysis:** run the agent's jobs on Ubuntu 24.04 ([f1dc350](https://github.com/nfdi4health/datashield-workflows/commit/f1dc3509b692416ff098abbcae605fe2385c6207))
* **analysis:** survive a failed repair call and a test-run timeout ([2285047](https://github.com/nfdi4health/datashield-workflows/commit/2285047779b774b6e93ce5f12591f82d50feffe1))
* **analysis:** the agent leaves its try outputs alone ([0ba677d](https://github.com/nfdi4health/datashield-workflows/commit/0ba677d50dd44b1b85266c8f7ab77f55525a1efd))
* **analysis:** the agent's try helper skips what DSLite can't run ([b7a4774](https://github.com/nfdi4health/datashield-workflows/commit/b7a477460fd48e544d623cce7dd9e1252625cc07))
* **analysis:** the agent's try runs work in the sandbox ([0e6d010](https://github.com/nfdi4health/datashield-workflows/commit/0e6d0106f5ad167b4be0929203146864090bed20))
* **analysis:** use the plan's symbol in the DSLite test setup ([4187d83](https://github.com/nfdi4health/datashield-workflows/commit/4187d83143b2f35581f2006651eb735ca19e0b6b))
* **authors:** never credit coding assistants such as Claude Code ([23f0ec7](https://github.com/nfdi4health/datashield-workflows/commit/23f0ec786c59f27b1c79fa76b5fd888846345d81)), closes [nfdi4health/dsAnalysis#30](https://github.com/nfdi4health/dsAnalysis/issues/30)
* bot PR descriptions keep their hidden state whole ([e1894a8](https://github.com/nfdi4health/datashield-workflows/commit/e1894a84d42365d5f1bfe194fcc39730450498ee)), closes [#89](https://github.com/nfdi4health/datashield-workflows/issues/89)
* breaking up dev and main into their respective ruleset-configs ([67daeed](https://github.com/nfdi4health/datashield-workflows/commit/67daeedcbd42433e4faeeab9b34ee6c452226576))
* build the PDF manual on Windows, show its LaTeX error, matrix-exclude input ([adc28b5](https://github.com/nfdi4health/datashield-workflows/commit/adc28b5cf2e3e7a7d8ca87ccd9a092380f3ad6ea)), closes [#101](https://github.com/nfdi4health/datashield-workflows/issues/101)
* build the PDF manual only on Linux and macOS with the released R ([1aa3b4a](https://github.com/nfdi4health/datashield-workflows/commit/1aa3b4ae289470c633f6a0883c65699ae16db009)), closes [#101](https://github.com/nfdi4health/datashield-workflows/issues/101)
* candidate issues give the share over all years and mark rising ones ([d4059ad](https://github.com/nfdi4health/datashield-workflows/commit/d4059ad0ad060158f63f43fe672667c31d9712b9))
* changing bot created suggest-branches behaviour ([00b6252](https://github.com/nfdi4health/datashield-workflows/commit/00b625263a87759799d9e661fb638c8089072807))
* changing ci and claude suggest behaviour due to github constraints on the suggest documentation API; hence going for commit action ([c4df524](https://github.com/nfdi4health/datashield-workflows/commit/c4df524d3491d54f64e560c209345e4ea4384484))
* changing function to receive proper feedback from GitHub ([60515b8](https://github.com/nfdi4health/datashield-workflows/commit/60515b8b630b74ca8a812dd591eb5b633f6800b9))
* changing input name for ruleset creation ([4d7a82b](https://github.com/nfdi4health/datashield-workflows/commit/4d7a82b296936bac2d39ec3c884bbe7e1e0cade8))
* changing name of bot branches for consistency and filter options ([bde8df0](https://github.com/nfdi4health/datashield-workflows/commit/bde8df0b13163be0f77ff2f6be5063e026116d4c))
* changing the way new contributors are added ([477d60f](https://github.com/nfdi4health/datashield-workflows/commit/477d60f3a4ed5d1b24ed4a8053762ea60687e843))
* check files again whose Claude call failed in an earlier run ([9c364c4](https://github.com/nfdi4health/datashield-workflows/commit/9c364c4669f3d8027910b7d3bb2e3b80a516891f))
* checkbox workflow also for full-review PRs ([9030d7e](https://github.com/nfdi4health/datashield-workflows/commit/9030d7e0b032a041af673f4810bb3a64e6550fe3)), closes [47/#48](https://github.com/47/datashield-workflows/issues/48)
* **ci:** self-tests and commitlint pass on Dependabot's pull requests ([d0b0c71](https://github.com/nfdi4health/datashield-workflows/commit/d0b0c712f388947b8d647aa0d7113dbadff77bdf)), closes [#39](https://github.com/nfdi4health/datashield-workflows/issues/39)
* Claude Code runs on the subscription without --bare ([86ad0dd](https://github.com/nfdi4health/datashield-workflows/commit/86ad0ddc379df924ea0c39f72feef3619506e8b9))
* collect-usage failed on the first day under bash -e ([1e5a576](https://github.com/nfdi4health/datashield-workflows/commit/1e5a5763f4bee62cb28c2c29d1232e714f07d9a6))
* collect-usage only counts workflows calling count-run in a uses: line ([abc3d29](https://github.com/nfdi4health/datashield-workflows/commit/abc3d29509385abf3c208ba55d9d30ab1ddda68b))
* conf fix problems with glmSLMA on test data not converging ([b82ecfc](https://github.com/nfdi4health/datashield-workflows/commit/b82ecfc55e2bccc3dd13e320865968f1665f7ed9))
* counter files for workflows calling count-run with $/ ([1a07d0d](https://github.com/nfdi4health/datashield-workflows/commit/1a07d0d754ac615d255e7c753df7cf783a5edc1d))
* cran-submit.yml sends only a new version ([b72d094](https://github.com/nfdi4health/datashield-workflows/commit/b72d094484af6dfd0444e3d2bf9055fea87030d0))
* dataframe creation ([22db640](https://github.com/nfdi4health/datashield-workflows/commit/22db6404d7cf1d4741ac5e22fcc745b80d6a24e4))
* draw deep workflow graph diagrams top to bottom ([b1793eb](https://github.com/nfdi4health/datashield-workflows/commit/b1793ebdac46eb9bd16d5a6ac49d67f938c03d1d))
* drop the old workflow name from test PR and issue texts ([84d29b9](https://github.com/nfdi4health/datashield-workflows/commit/84d29b95831f483301393c93e4a67bda2fcf5f13))
* exchange bot-triaged for bot-completed only when the PR is open ([0da6189](https://github.com/nfdi4health/datashield-workflows/commit/0da618986c3a599b5d97c6dd41161a3935a65f77))
* explicitely stating that the checked out reference for building a release needs to come from the main branch ([4aa1faa](https://github.com/nfdi4health/datashield-workflows/commit/4aa1faa06fc5cf9d84445ad1d57d4474f0be201a))
* forbid try()/tryCatch() around code under test in generated tests ([ebf7b43](https://github.com/nfdi4health/datashield-workflows/commit/ebf7b43d385a0316a439018a37188ef6b3b49a92))
* **implementer:** let the agent run when a bot started the workflow ([2985854](https://github.com/nfdi4health/datashield-workflows/commit/29858541fa168796fd1477a8c685f7f3da9562f7)), closes [#58](https://github.com/nfdi4health/datashield-workflows/issues/58)
* **implementer:** reviews saved from the reviewers' answers; findings of the first run ([b0a9e19](https://github.com/nfdi4health/datashield-workflows/commit/b0a9e19bbefa1d9df898b3a47070373f62903bc6)), closes [#58](https://github.com/nfdi4health/datashield-workflows/issues/58) [#84](https://github.com/nfdi4health/datashield-workflows/issues/84) [#64](https://github.com/nfdi4health/datashield-workflows/issues/64)
* **implementer:** start the runner with the bots' App ([4e2d339](https://github.com/nfdi4health/datashield-workflows/commit/4e2d339f10a93cba4d75949da9384965f16bf85a))
* **implementer:** the composite action passes its outputs on ([13e1e59](https://github.com/nfdi4health/datashield-workflows/commit/13e1e599a93afe34c73514c87668e3562d4bd182)), closes [#58](https://github.com/nfdi4health/datashield-workflows/issues/58)
* indentation ([77acbd4](https://github.com/nfdi4health/datashield-workflows/commit/77acbd4ec163f5ae44fdad17ac2c286fa486a22e))
* literature watch after the pilot: Sonnet, statistics subsection first, sharper variants ([0c1414f](https://github.com/nfdi4health/datashield-workflows/commit/0c1414f52e9810371ec543179dd67696467ad6e9))
* log the tool definition when the API rejects a request ([9351db8](https://github.com/nfdi4health/datashield-workflows/commit/9351db8f5ac361e016a7535ea970e36c9282e378))
* missing comma ([6851b01](https://github.com/nfdi4health/datashield-workflows/commit/6851b01d404eb7f1debd4b3209cd01453c72551d))
* name the label for declined copies `declined` ([2dfc172](https://github.com/nfdi4health/datashield-workflows/commit/2dfc172028ecd5a1166a4e30e664bb34a650e45e))
* naming and pathing of reusable action ([bfa071f](https://github.com/nfdi4health/datashield-workflows/commit/bfa071f40e0fac94fa4390c54c68bbd1535525b7))
* naming check findings on real dsBase code ([f88a708](https://github.com/nfdi4health/datashield-workflows/commit/f88a7082e91dca57916bd83f4d5aa7d1cf0d5689))
* never credit Claude Code's commits under the login claude ([3a00a17](https://github.com/nfdi4health/datashield-workflows/commit/3a00a1797432779a4cd990787898767d48efbe07)), closes [#78](https://github.com/nfdi4health/datashield-workflows/issues/78)
* old paths were not updated earlier ([494662f](https://github.com/nfdi4health/datashield-workflows/commit/494662f1637da3df3e36dd55495152c92636b628))
* one step only repair was failing due to missing array ([5f64aa1](https://github.com/nfdi4health/datashield-workflows/commit/5f64aa10be2784228395a11aaac17d97ea510d08))
* only treat open PRs as existing suggestion PRs ([c0dab67](https://github.com/nfdi4health/datashield-workflows/commit/c0dab67dd837014744520f78a34bf11e6fea9a25)), closes [#18](https://github.com/nfdi4health/datashield-workflows/issues/18)
* pathing ([edae0e7](https://github.com/nfdi4health/datashield-workflows/commit/edae0e7cb6760bc9dc638994483e7da12358abcc))
* push suggestion branches with the App token; move the commit logic into a script ([1ec89fc](https://github.com/nfdi4health/datashield-workflows/commit/1ec89fc968a5ea23cdcc97c7e56c3b7fd0bc4a0b)), closes [#25](https://github.com/nfdi4health/datashield-workflows/issues/25)
* **r-cmd-check:** a time limit for each check job ([259747b](https://github.com/nfdi4health/datashield-workflows/commit/259747b7a26f3cc9c796bffddeb40f0b9f93dfbc)), closes [#88](https://github.com/nfdi4health/datashield-workflows/issues/88)
* **r-cmd-check:** leave the normal check exactly as it was ([62f5d37](https://github.com/nfdi4health/datashield-workflows/commit/62f5d371e5fbe2fb72a6a3717177f2da7f57b3a5))
* re-instating getting an installation token for the reusable workflow ([edcc0be](https://github.com/nfdi4health/datashield-workflows/commit/edcc0befe2545987b7ef9587112fe27c34ad0d77))
* read Claude settings from config/claude.yml ([8119cbf](https://github.com/nfdi4health/datashield-workflows/commit/8119cbf6f5d11c4ac327e0f22c3c1ca74e5e7dfb))
* read the analysis bot's function catalogue from packages.json ([11de8b6](https://github.com/nfdi4health/datashield-workflows/commit/11de8b670fa01a12f4ef262bf310f05c01c22cf0))
* release chain survives other labels; release comments get an issues token ([12ba5db](https://github.com/nfdi4health/datashield-workflows/commit/12ba5db9491ae95999f1817f5c20d03806cdeca9))
* release config uses the GitHub plugin's comment conditions ([4a4968f](https://github.com/nfdi4health/datashield-workflows/commit/4a4968f672a65dbed783cc86575d46e1f68a2fec))
* release configs recognise "feat!:" as a breaking change ([8cd6d51](https://github.com/nfdi4health/datashield-workflows/commit/8cd6d51adcf8fe21202f444bea04e90bcd87cdc8))
* **release-issues:** input branch; issues closed by hand go with the release ([1f98fa1](https://github.com/nfdi4health/datashield-workflows/commit/1f98fa1137fb066a62a497955f433af8ac8528f3))
* **release-issues:** no failure when no issue is named ([0207b0a](https://github.com/nfdi4health/datashield-workflows/commit/0207b0a782c54066e93544048911a466e1466663)), closes [#n](https://github.com/nfdi4health/datashield-workflows/issues/n)
* remove the action's credential helper in the implementer's session ([a6a48f5](https://github.com/nfdi4health/datashield-workflows/commit/a6a48f54ad210e68237c226ec2eb44b47e55ab12))
* renew the Anthropic token when it expires during a long run ([5c7527d](https://github.com/nfdi4health/datashield-workflows/commit/5c7527dc617d54c757f71ccddff69ff8d416c203))
* renew the hub token during long literature watch runs ([c2ea4a3](https://github.com/nfdi4health/datashield-workflows/commit/c2ea4a335def8033c6f9060022f5574bffdc5b56))
* replace a project's lists of mappings in config merges ([12b7d11](https://github.com/nfdi4health/datashield-workflows/commit/12b7d11684a6e0d4a1ce66fabc34730883c3c260))
* retry a triage that failed at the subscription's limit once ([67e1154](https://github.com/nfdi4health/datashield-workflows/commit/67e115462d2f77f93ebf710ceac53c0a2d2e0e35))
* routed copies say that discussion and work happen in the package ([b44f9d4](https://github.com/nfdi4health/datashield-workflows/commit/b44f9d49dae93aeec2236a44104892ae56f08606))
* roxygen bot regenerates the man pages of the blocks it changes ([795df0d](https://github.com/nfdi4health/datashield-workflows/commit/795df0dd2b01e710103634a625a2ce43c14a26aa)), closes [39/#43](https://github.com/39/datashield-workflows/issues/43)
* roxygen report and comments point to suggestion-policy.yml ([23f82bb](https://github.com/nfdi4health/datashield-workflows/commit/23f82bb2c423eb2b42107dd513b1325006286403)), closes [#47](https://github.com/nfdi4health/datashield-workflows/issues/47)
* ruleset implemented too early ([0a95a43](https://github.com/nfdi4health/datashield-workflows/commit/0a95a438814c38883c3b48935f3b1f718c420ca1))
* run generated tests without credentials, declare their packages ([aaf2c18](https://github.com/nfdi4health/datashield-workflows/commit/aaf2c18ad2f47a3e157b1088fddc420308733ae5))
* sandbox probe leaves out the sandbox's own proxy helper ([989bf3a](https://github.com/nfdi4health/datashield-workflows/commit/989bf3aa693fd3a22e42b3379eaa2c3f70b7303b))
* sandbox probe names the credential helper it finds ([f7aee94](https://github.com/nfdi4health/datashield-workflows/commit/f7aee943101077bc572e99066322e1540917173e))
* sandbox probe prints its table to the log and checks remote URLs ([c6b277a](https://github.com/nfdi4health/datashield-workflows/commit/c6b277a16c843f8becae50d57953e08d02321ce4))
* shared files from the workflow's own commit via the shared-files action ([25acb84](https://github.com/nfdi4health/datashield-workflows/commit/25acb84baf2105cb1f1518d6964c73d43be7e175))
* shellcheck notes in the branch cleanup and its tests ([f33ce8b](https://github.com/nfdi4health/datashield-workflows/commit/f33ce8b1421d30cb662d258e3ce7be0a2962aacb))
* start the implementer's next run only while an approved issue waits ([fd026c4](https://github.com/nfdi4health/datashield-workflows/commit/fd026c4855fbdf32a7b08892adab27a7404cc347))
* static checks pass with the current shellcheck ([8cd0395](https://github.com/nfdi4health/datashield-workflows/commit/8cd03955a0a6e327025225a0b2b8b22dfa3151ac))
* stop commit-and-push retries when the branch hasn't moved on ([1914723](https://github.com/nfdi4health/datashield-workflows/commit/19147231966aba7c4206ce5832d471eff333b394))
* subscription gate's App token only for this repository, metadata read ([20ea9f8](https://github.com/nfdi4health/datashield-workflows/commit/20ea9f8b8c91c171752d248812269e7d3af00df2))
* test bot never replaces base R functions, and tests the installed package ([927800f](https://github.com/nfdi4health/datashield-workflows/commit/927800fb1e259e8805586e92df0c5a69d8dddd8b)), closes [38/#41](https://github.com/38/datashield-workflows/issues/41)
* test bot's base-function check copes with empty arguments ([42465a4](https://github.com/nfdi4health/datashield-workflows/commit/42465a4e0a145350a07eba74061ab47abb3b6bff)), closes [#53](https://github.com/nfdi4health/datashield-workflows/issues/53)
* test data summary sources setup files with TESTTHAT set ([9514c58](https://github.com/nfdi4health/datashield-workflows/commit/9514c58c9bf3cae6ddd148ec7437d9b119c61838))
* **tests:** no comment per failed generated test ([76f9094](https://github.com/nfdi4health/datashield-workflows/commit/76f9094b497014eedd869600e0e7fd4b0ca2a331))
* the analysis bot doesn't install resourcer for the test run ([687f1c2](https://github.com/nfdi4health/datashield-workflows/commit/687f1c2f9e9dc33bb99c49052cf5e69a2d377e25)), closes [nfdi4health/dsAnalysis#74](https://github.com/nfdi4health/dsAnalysis/issues/74)
* the analysis bot loads all of dsAnalysis' R/ ([3f867ac](https://github.com/nfdi4health/datashield-workflows/commit/3f867acb1fce620865da91ba2759d02946d920e1))
* the author's comment restarts the wait before the first triage ([6904f7f](https://github.com/nfdi4health/datashield-workflows/commit/6904f7fe78e2f9271e5f34d1cb4e1088005ca57f))
* the author's edit counts as an objection to a triage ([2c24d30](https://github.com/nfdi4health/datashield-workflows/commit/2c24d30e456f796206c860cee5f52311442c8f1a))
* the branch cleanup keeps the base of open bot PRs ([8ba2ee6](https://github.com/nfdi4health/datashield-workflows/commit/8ba2ee63ac06864904b8bb4e63a32fd4b4f13901)), closes [131/#132](https://github.com/131/datashield-workflows/issues/132) [75/#77](https://github.com/75/datashield-workflows/issues/77)
* the CRAN waiting-time check reads the cran-* tags ([0bc4c08](https://github.com/nfdi4health/datashield-workflows/commit/0bc4c08435ee3d42caed82af57df636a83db2d70))
* the gate compares who acted, on edits as on comments ([2fd4c4f](https://github.com/nfdi4health/datashield-workflows/commit/2fd4c4feebd9e2f2b6a0a93e492d7c194a763a3e))
* the merge step only merges an open pull request ([ecf4b3a](https://github.com/nfdi4health/datashield-workflows/commit/ecf4b3ad06a2445dd96b2239cd65ed43ea91c023))
* the prompt says the comments are the whole conversation ([133b716](https://github.com/nfdi4health/datashield-workflows/commit/133b716458deca14f27bec9cdca44077244df1bc))
* the release closes the issues it ships itself ([fb40e02](https://github.com/nfdi4health/datashield-workflows/commit/fb40e02f3bb863158f713cfda5508b230973e747)), closes [#95](https://github.com/nfdi4health/datashield-workflows/issues/95)
* the test bot doesn't write tests that expect a bug ([f1cc5b1](https://github.com/nfdi4health/datashield-workflows/commit/f1cc5b183aff5881c08a1634b413e0e65c16d8d7))
* the test bot survives malformed arrays in Claude's answer ([73c3565](https://github.com/nfdi4health/datashield-workflows/commit/73c3565687c291dac94b4494ca4ee311961f5506)), closes [#74](https://github.com/nfdi4health/datashield-workflows/issues/74)
* ticking a box keeps the report's provenance ([6cc926e](https://github.com/nfdi4health/datashield-workflows/commit/6cc926e1105ec1933a956a80f917e504c6ad9dda))
* tool schema enums are always JSON arrays ([524355a](https://github.com/nfdi4health/datashield-workflows/commit/524355a624798f5ca8836f22adf6096927ec0c73))
* trailing whitespace doesn't change a step's plan hash ([14a5a19](https://github.com/nfdi4health/datashield-workflows/commit/14a5a19372d3a73baa046ac7d84adc93421058cc))
* **triage:** allowed-logins optional, empty by default ([0e5329a](https://github.com/nfdi4health/datashield-workflows/commit/0e5329a1d78033a64b9c5e3ba4aec34b897a073f))
* **triage:** keep examples, imports and export in the documentation ([049492a](https://github.com/nfdi4health/datashield-workflows/commit/049492a32bca6fa37f53433cd454a188992ef7e6))
* **triage:** related issues keep other bots' comments; shortlist sees 1000 characters ([de7b292](https://github.com/nfdi4health/datashield-workflows/commit/de7b2923db465bbf722da720fe9a07be4012ea59))
* **triage:** Sonnet 5.5, required allowed-logins, all comments, closed issues ([2b3e718](https://github.com/nfdi4health/datashield-workflows/commit/2b3e71801f7139e22cc3bf6c32f3930a74b3b31a))
* write workflow diagrams to .github/workflow-graphs/README.md ([9933443](https://github.com/nfdi4health/datashield-workflows/commit/993344360ceb2bc2aeee09eb15a8bda2a4bb545a))
* wrong name of github-actions check job ([b205004](https://github.com/nfdi4health/datashield-workflows/commit/b205004f92c9f58bcbef497fadc4e1d0db00b92e))
* wrong pathing ([7ea5682](https://github.com/nfdi4health/datashield-workflows/commit/7ea5682f0aec1bceab4538547e4e545c5484e7be))
* wrong pathing ([c024905](https://github.com/nfdi4health/datashield-workflows/commit/c024905e1ca282391a99dce150f59e262497fa60))

### Code Refactoring

* a general x, y pair instead of a list of functions ([330465b](https://github.com/nfdi4health/datashield-workflows/commit/330465b7c31b3ed2677227edc4d03f95d2ccdf1d))
* all config files YAML, merged over the defaults (C) ([f3b2a0b](https://github.com/nfdi4health/datashield-workflows/commit/f3b2a0bbaf1a9ff0f1b05ea4f40cf188584dc208))
* analysis bot model and effort only from the inputs ([fa85a7f](https://github.com/nfdi4health/datashield-workflows/commit/fa85a7f45642913163f0e0acca3540f71d1f1e8f))
* class omics split into eset, genotype and exposome ([2488b8e](https://github.com/nfdi4health/datashield-workflows/commit/2488b8e23255cb33559c16be418a5699445e5d0b))
* consistent input names, before v1 ([d4ffbee](https://github.com/nfdi4health/datashield-workflows/commit/d4ffbeef518d33cef44e5f47b5814ecdacf2f6cc))
* drop the dsanalysis-repository input ([d6fef1c](https://github.com/nfdi4health/datashield-workflows/commit/d6fef1cfb58f4191ba4b1c1c626bcfeb75c25c8e))
* naming rules split into package and argument rules ([a85c0f7](https://github.com/nfdi4health/datashield-workflows/commit/a85c0f741ea2ee385da3a34586f2a32267a793a5))
* no column suffix, columns get style only ([3722871](https://github.com/nfdi4health/datashield-workflows/commit/37228710b106cbeb93437d4ec25e77cff97fa02b))
* no max-tokens input in the analysis workflow ([28ff4ab](https://github.com/nfdi4health/datashield-workflows/commit/28ff4ab47adff6801cee5f72d87a3c65803d5862))
* rename r-cmd-check and authors-suggest workflows, drop app-id ([6213e64](https://github.com/nfdi4health/datashield-workflows/commit/6213e6484401292ef26da9c13bbe127fa67319a5))
* test file names follow the function name rules ([66b174d](https://github.com/nfdi4health/datashield-workflows/commit/66b174d6a35a0bea18af239f8364ddcd21e0f9fa))
* test file names must name a function ([cbf5a0f](https://github.com/nfdi4health/datashield-workflows/commit/cbf5a0f6895396eaa4f7927c8df6637209c26263))
* the hub's pipeline moved to datashield-function-ideas ([26a61d2](https://github.com/nfdi4health/datashield-workflows/commit/26a61d2d0220c86fbd1fd68680f86f3c3c39dc34))
