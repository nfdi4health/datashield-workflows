# v1 planning round (2026-10-16)

The user's plan for the next days, discussed item by item. Details live
in the notes linked per item.

**State 2026-12-01:** §1–§6 are built and merged into `main`. Left for
v1: switching on this repository's releases (`RELEASE_ENABLED`, then
`@v1` in examples and docs) and deleting the `usage-data` branch; §8 and
§9 come after v1. The current list is STILL OPEN in `CLAUDE.md`.

Order: decisions and infrastructure design → move/rename + `v1` (one
round of caller changes) → refactoring → new workflows.

## 1. Move, rename, versioning, testing

- Transfer `FlorianSchw/package-workflows` → **`nfdi4health/datashield-workflows`**
  (the user does the transfer). One repo for everything; DataSHIELD vs.
  other use is a counting dimension, set by an explicit input.
- Branch model main / dev / feature; default branch `main`; automatic
  semantic-release on merge into `main` (`vX.Y.Z` plus a moving `v1`).
  Only `dev` may merge into `main` (own `require-head-branch.yml`).
- **Prerequisite:** workflows use actions and scripts from their own
  commit (`.shared-workflows` copied by the `shared-files` action — not a checkout at `github.job_workflow_sha`, which is empty — and local action
  paths) — else `@v1` and self-tests run `main`'s code.
- **Testing:** actionlint, zizmor, shellcheck; testthat (Claude mocked)
  and bats; self-test workflows on **made-up fixture packages only**
  (plain R package, DataSHIELD client/server pair, dsAnalysis project)
  with recorded Claude answers — all on every PR and push. A real-Claude
  smoke test (one call per kind, 5 calls, ~$0.30–1) on PRs into `main`
  (required by the `main` ruleset) and monthly. Federation rules for
  the repo's own tests match by prefix (`@refs/pull/<n>/merge`); its own
  test runs are not counted.
  - **Built (branch `v1/foundation`):** `ci.yml` (testthat, shell tests,
    actionlint, shellcheck, zizmor; green since `e3db7a6`). End-to-end
    runs of `suggest_roxygen.R` and `suggest_tests.R` on the made-up
    `tests/fixtures/r-package` with recorded answers
    (`tests/fixtures/claude-answers/r-package.json`, by tool name, in call
    order), in-process via `run_entry_script_mocked()` (httr2's mocking:
    Claude gets the recorded answer, GitHub a 404) —
    `test-entry-scripts.R`. Naming check/apply run end to end on the
    `ds-client`/`ds-server` pair.
  - Authors bot end to end too (git commits in the fixture, recorded
    GitHub API answers).
  - **Decided 2026-10-19 (user):** the workflow-level self-test gets a
    hidden test input (e.g. `self-test-fixture: r-package`, empty for
    callers): fixture instead of the caller checkout, recorded answers
    instead of the token step, no push or PR. The smoke test's
    federation rule is created at the move, for
    `nfdi4health/datashield-workflows` directly. **Built** the same day:
    `REPO-self-test.yml` (roxygen, tests, authors, and since then the
    analysis bot on a dsAnalysis project fixture with DSLite).
  - The smoke test with real calls: built 2026-11-13 on the
    owner's subscription (user): `smoke-test.yml`, `tests/smoke/`
    — the roxygen and test entry scripts on the fixture package with real
    answers through Claude Code; no federation rule needed. The analysis
    bot isn't in it (DSLite and the agent sandbox; the live callers cover
    it).

## 2. Secrets

No change for now: callers keep mapping their secrets (App or PAT).
Other organisations bring their own Anthropic organization.

## 3. Subscription vs. API

Others trigger → API with WIF. Only the user triggers (implementer,
researcher, refactor agent) → the user's subscription from a central
private agent repo. See [claude-subscription-auth.md](claude-subscription-auth.md)
and [issue-agents.md](issue-agents.md).

## 4. KPI repo

Private `nfdi4health/datashield-kpi-reporting`; collector moves there;
raw counts first; fresh counting at v1. See
[usage-counting.md](usage-counting.md).

## 5. Infrastructure as code (Anthropic + GitHub secrets)

- **Where:** the user's existing private governance repo (rulesets),
  extended — "GitHub and Anthropic configuration as code". Agents never
  run there (they read untrusted issue text); the KPI repo stays
  separate (others may get access).
- **Anthropic side:** a YAML (workspaces, service accounts, one
  federation rule per workflow per owner) reconciled by a script through
  the Admin API: create what's missing, report differences, delete
  nothing without confirmation. Only the user's own Anthropic
  organization.
  - Service accounts and federation rules need an **`org:admin` OAuth
    token** (an Admin API key can't manage them). In CI via **WIF**: one
    federation rule with `oauth_scope: org:admin`, created once in the
    Console, accepting only `main` of the governance repo in the
    `anthropic-admin` environment. No stored key; tokens live minutes.
  - No permission subsets for admin tokens; the boundary is who can get
    one (the rule). Payment and spend settings aren't in the Admin API;
    **spend limits per workspace stay a one-time Console setting** and
    cap the damage of the main abuse path (someone creating a rule for
    their own repo).
  - Rules can't be edited, only archived and recreated → **new IDs** →
    callers' secrets change; the script reports which, and the GitHub
    side can write them. The repo move needs new rules anyway.
- **GitHub side:** secrets and variables of the user's repos from the
  same YAML; a fine-grained PAT (Secrets: write, Variables: write,
  selected repos, with expiry) in the `github-admin` environment.
- **Triggers:** PR → checks without any credentials (no admin token on
  PR branches); push to `main` → apply (the merge of the user's own PR is
  the approval); manual run as an alternative. A required reviewer on the
  environments is optional.
- **Security:** 2FA (passkey) on GitHub and the Anthropic Console; one
  environment per credential; actions pinned to commit SHAs; manual and
  `main` triggers only, no untrusted input; ruleset on `main`: PRs only,
  no force push or deletion, **signed commits** (the user wants signing;
  today the user pushes over HTTPS with a PAT — SSH signing works
  independently: a key used only for signing, registered on GitHub as a
  signing key; set up when the governance repo is built).

**Checked against Anthropic's docs (2026-10-20)** — corrections to the
above:
- Federation rules **can be updated** (`POST /v1/organizations/federation_rules/{id}`:
  `match`, `target`, `name`, scope, workspaces; only `issuer_id` is
  fixed). IDs stay stable, so neither the move nor a wider match changes
  callers' secrets.
- A prefix match on `job_workflow_ref` is a CEL `condition`
  (`claims.job_workflow_ref.startsWith("<repo>/.github/workflows/<file>@")`);
  `claims` are exact only. Rules on GitHub's shared issuer must also pin
  the tenant (`repo:<owner>/…` subject prefix or `repository_owner`).
- Only an `org:admin` OAuth token works on these endpoints (no Admin API
  key). The workload's token can manage only `workspace:developer` /
  `workspace:inference` rules and developer-role service accounts; the
  `org:admin` bootstrap rule (admin service account, subject pinned to
  the governance repo's `main` exactly, a dedicated issuer recommended)
  is made in the Console once.
- GitHub OIDC tokens carry `jti`: one exchange per token.

**Decided 2026-10-20 (user): governance repo first** (order b): its
first run widens dsSupportClient's existing rules to a prefix match, then
the CI test round. Scripts in R, not bash (user). Work in
`repo-governance` on a feature branch.

**Outcome 2026-10-21: the Anthropic side stays manual.** Built and run
(federated `org:admin` rule, token exchange succeeded), but every Admin
API call answered 404 (403 for workspaces), also with the user's own
`ant auth login` token: the Admin API is unavailable for individual
Anthropic accounts ("Florian's Individual Org"), and converting to a team
organization is not an option (user). Should have been checked first.
The script was removed; `anthropic/config.json` in repo-governance stays
as the hand-kept record of all service accounts, rules and IDs, the
README there describes how a rule is set up by hand. Rules are changed in
the Console. Revisit only if the bots move to a team or institute
organization (e.g. at the move to nfdi4health).

**Drafts** in [v1-drafts/](v1-drafts/README.md), since applied: the
rulesets (repo-governance), this repository's PR checks and release
(`REPO-pr-checks.yml`, `REPO-release.yml`).

## 6. Refactoring — all before v1 (user's decision)

From [claude-workflow-review.md](claude-workflow-review.md) and the open
items, **all of A–J before v1**:

- **A** Self-contained workflows (actions and scripts from their own
  commit) — prerequisite for `@v1` and the self-tests.
- **B** Review all inputs once (names such as `sweep-base` that no longer
  fit, descriptions, defaults); `datashield` input for authors.
  Proposal (8 changes, for the user): [v1-input-review.md](v1-input-review.md).
- **C** Config files: all YAML, all merged key by key over the defaults
  (today JSON/YAML mixed, most overrides replace the whole file).
- **D** The policy file `config/suggestion-policy.yml` (reasons,
  thresholds, report routing).
  C and D proposal (for the user): [v1-config-proposal.md](v1-config-proposal.md),
  draft file [v1-drafts/suggestion-policy.yml](v1-drafts/suggestion-policy.yml).
- ~~**E** `strict: true` for all Claude calls (drops the analysis bot's
  "array as JSON string" workaround).~~ Done (`f3ef6a7`).
- ~~**F** Failure classification once per function, plus an R pre-check for
  obvious failures.~~ Done (`f3ef6a7`).
- ~~**G** One `claude` object instead of global variables.~~ Done
  (`407431b`).
- ~~**H** Merge the two R-file parsers (`parse_r_file()`,
  `read_r_definitions()`).~~ Done: `read_r_definitions()` and
  `roxygen_params()` moved to `shared/`; `parse_r_file()` and
  `package_function_names()` find definitions through it (R's parser
  instead of a column-0 regex), keeping `parse_r_file()`'s output for the
  write-back (minus the unused `fn_header`). A file that doesn't parse
  now counts as having no function (warning). Tests in
  `test-shared-parse.R`.
- ~~**I** Test and roxygen main loops as functions; shared skeleton.~~
  Done: `review_files()` (shared loop: parse, review, sum stats and
  changed files) with `review_roxygen_file()` / `review_test_file()` as
  the per-file step, each taking a `ctx` list instead of the entry
  script's variables; `try_claude_call()` (failed call → warning +
  retry note, shared); the test bot's per-test-file loop is
  `apply_function_test_changes()`, `run_quietly` is
  `run_tests_quietly()`. The entry scripts keep setup and reporting.
  Tests with made-up Claude answers in `test-roxygen-bot.R` and
  `test-test-bot.R` (`local_global_mock()` in the helper). Behaviour
  unchanged except the failed-call log line of the test bot, which now
  names `fn()` like its warning.
- **J** Review prompts and context; remove hard-coded workarounds — e.g.
  `ds.glmSLMA` / forest plots are both prose in
  `analysis-script-prompt.md` and `excluded_functions` in
  `analysis-suggest.yml`: exclusions only in config, each with a reason,
  written into the prompt by R. Start with a systematic prompt audit
  (outdated rules, instructions the schema or R already enforce,
  duplicates, context sent but unused).
  ~~Step 1 done: [prompt-audit.md](prompt-audit.md) — 9 findings, 6 with
  proposed hunks (A–F), nothing applied. Step 2 (choose hunks, test
  before/after in the CI round) needs the user; hunk B depends on C.~~
  **Done 2026-10-26:** hunks A–F applied (2026-10-19) and run in the CI
  test round (2026-10-21, roxygen and tests on dsSupportClient, no
  regressions seen); second pass (prompts, R special cases, context
  sizes) found nothing further — details at the end of
  [prompt-audit.md](prompt-audit.md). Flags 7–9 stay, each with the
  condition to revisit.

- **K** Provenance on every bot output (user, 2026-11-12): model, prompt
  hash, config version and workflow commit in each bot PR's report footer
  (or commit trailer); roxygen, tests, analysis. Nothing records it today
  and it can't be reconstructed later. Est. ½–1 day.
- **L** Outcome record, collecting only (user, 2026-11-12; analysis after
  v1): when a bot PR is closed or merged, `suggestion-choices.yml` (also on
  `closed`) writes a hidden record into its description — choices per
  finding, the edit diff of accepted findings, review line comments matched
  to findings, provenance. No storage, no secret, nothing leaves the
  repository. Est. 2–3 days plus tests and docs. Design in
  [feedback-loop.md](feedback-loop.md).

- **M** The implementer's next batch (user, 2026-11-12: before v1), all
  decided in [implementer-plan.md](implementer-plan.md): disclosure
  deviations go back to the writer; inputs `branch` / `server` /
  `server-branch` and `open-pull-request`; the GitHub issue type before
  labels, feature beating fix; the writer stops and asks on a server
  change; the triage "Affects" line; answers to a spec's open questions
  start a new triage, plus one extra triage beyond the limit; a
  maintainer's objection overrides a duplicate verdict.

- **N** A subscription pathway next to WIF for the roxygen, test and
  analysis bots (user, 2026-11-12: analysis projects are usually one
  person's, and packages often have no collaborators, e.g.
  `FlorianSchw/dsClusterAnalysis(Client)`). **Same prompts, schemas and
  config; only the transport differs** — one source of truth for the
  Claude work, also for agents and skills. Design in
  [claude-subscription-auth.md](claude-subscription-auth.md), section
  "Subscription pathway (2026-11-12)".

- **O — high priority** The analysis bot becomes an agent (user,
  2026-11-12). Roxygen and tests stay single calls driven by R (on either
  transport, item N); the analysis scripts are open-ended work and suit an
  agent: Claude Code looks at the mock data objects itself, tries and
  repairs code over several rounds, reads the installed client packages'
  help. **R keeps the frame:** reading the plan, building the mock data,
  the gates (every DataSHIELD call checked against the installed client
  functions, the DSLite run), never overwriting scripts the analyst
  edited, the PR. Step by step as today, so a run can resume at the next
  step after a usage limit. **Privacy promise kept by the sandbox:** deny
  `R/01_DS_Login.R` and `.Renviron` (dsAnalysis's README promises the
  login file and credentials are never sent) — tested before release.
  Transport: Claude Code takes either the analyst's subscription token or
  WIF, so this also gives the analysis bot its subscription pathway.
  **Why high:** a colleague of the user (DataSHIELD analyst, own Claude
  subscription) is introduced on 2026-11-13 and prepares her real
  analysis plan over the following days; the plan format
  (`examples/analysis-plan.yml`) stays the interface, so her work carries
  over. To tell her: with a consumer subscription, her plan's content
  falls under the consumer terms — check the "Help improve Claude"
  setting before a real plan goes in.

- **State on 2026-11-13:** K, L, M, N and O are built (K/L/N in the docs
  pass of 2026-11-12, M on `agent-suggest/feat/implementer`, O tested in
  the model comparison on DataSHIELD_CONF_DEMO with the fixes #84 and #87).

- **Decided 2026-11-13 (user), to build before v1:**
  - **Implementer branches:** the roxygen, test and authors bots review
    `agent-suggest/<type>/issue-<n>` branches again, but skip the
    implementer's own commits (as `bot_names` does for the bots'
    commits); a person's later commits there get reviewed.
  - **Smoke test with real Claude calls** (§1): on the user's
    subscription (`CLAUDE_CODE_OAUTH_TOKEN` in this repository; only the
    user works here), not WIF; on PRs into `main` and monthly.
  - **Own releases:** published directly, no drafts (callers pin the
    moving `v1`). Issues: `release-issues.yml` in this repository's
    release chain (`next-release` → `released`), no extra
    semantic-release comments.

- **To think about before v1 (user, 2026-11-12):** (decided 2026-11-13,
  see above) the roxygen, test and
  authors bots skip the implementer's branches (`agent-suggest/<type>/issue-<n>`),
  so a person's own commits pushed onto such a branch later aren't reviewed
  either. Recorded as accepted for now ([implementer-plan.md](implementer-plan.md),
  "Documentation and tests inside the run"); options: skip only commits by
  the implementer (as `bot_names` does for the bots' own commits) instead of
  the whole branch.

## 6b. The hub and the researcher — before v1 (user, 2026-11-10)

The user named the researcher (skill and workflow) as part of the work
before v1 on 2026-11-10; the design was in [issue-agents.md](issue-agents.md),
"A central hub" (2026-11-11). **Since 2026-11-19 the hub's pipeline and its
design notes live in the hub itself** (`dev-notes/hub-design.md` there);
nothing of it is left in this repository but the shared helpers it uses. Hub: `nfdi4health/datashield-function-ideas`
(created by the user 2026-11-13, main only, the researcher on the user's
subscription). **Built 2026-11-13, not yet run:** routing
(`route-idea.yml`), the researcher's phase 0 (`methods-scan.yml`, mode
`pilot`), the analysis bot's gap links pointing to the hub, the hub's
basics. **Moved into the runner the same day** (user): the runner calls
`methods-scan.yml` in the implementer's queue, the hub starts it with
`methods-scan-start.yml`. **Renamed 2026-11-16** to `literature-watch.yml`:
all queries per run, the month's data and report in
`literature-watch/{data,reports}/YYYY-MM.*` by one pull request. **Decided
2026-11-16:** names classified and "Exists?" decided by Claude (Opus 5.5)
with evidence checked in R, no per-entry review by people
([issue-agents.md](issue-agents.md), "Classification and 'Exists?' by
Claude"). **Next:** the pilot run (needs
the runner's secrets), then
by its result the vocabulary round, backfill and the monthly candidate PR
with the three boxes; mirroring a routed issue's status back; the step
from hub issue to design note and the implementer's new functions (still
"another day").

## 7. New workflows — after v1 (user's decision)

None before v1: they build on the refactored foundation, and they are
the first real use of the new branch model (feature → dev → main,
release). Order: label integrity → learning loop (collecting moved before v1, see K/L) →
issue triage → ~~spec review~~ → central agent repo with implementer,
researcher, refactor agent. Design in [issue-agents.md](issue-agents.md).
(Since then label integrity, triage, the implementer and the researcher's
first phase were built before v1 after all. **No spec review step**
(decided 2026-11-06): the triage comment is the spec, `bot-proceed` the
only approval; noted here 2026-11-16, the list above was older.)

## 8. After v1: fewer checks on pull requests (user, 2026-11-12)

The `dev` → `main` pull request shows a long list of checks ("a million
required checks"), though the `workflows-main` ruleset requires only four
(R unit tests, Shell script tests, Static checks, head-branch). The rest are
everything else that runs on a pull request: CI, the self-tests (roxygen,
tests, authors, analysis, Check the results), PR checks (commitlint,
head-branch), cleanup. Most already ran when each change went into `dev`,
so a release pull request repeats them. To review after v1:
- which checks a `dev` → `main` pull request needs at all (e.g. only the
  four required ones; the self-tests ran on the feature pull requests and
  on the push to `dev`);
- whether the self-tests can be one job with a matrix, or run only on
  pushes to `dev` / a schedule instead of every pull request;
- the same list per caller repository (dsAnalysis and dsSupportClient show
  many bot and keepalive jobs on every pull request, most skipped).
Required checks can't take path filters (a skipped required check blocks
the merge), so trimming happens on the optional ones.

## 9. Release merges and the dev ruleset (user, 2026-11-12: fix at some point)

Found on #80: the live `workflows-main` ruleset had "Require branches to be
up to date before merging" switched on (`strict_required_status_checks_policy:
true`), although repo-governance's file says `false`. Each `dev` → `main`
merge leaves a merge commit only on `main`, so every release pull request
was "out of date"; "Update branch" pushes `main` into `dev` directly, which
the `dev` ruleset refuses (pull request and `commit-messages / lint`
required). Switched off by hand for #80. To fix properly:
- **Back-merge after each release:** a job at the end of the release chain
  merges `main` into `dev` with the App token; the App becomes a bypass
  actor on `workflows-dev` (none today). Then `dev` carries the release
  merges and, once releases run, `CHANGELOG.md`; "strict" could be switched
  back on.
  **Built differently, 2026-12-15** (user, after the four package releases
  of that day: "a lot of downside to the merge action"): `release-update-branch.yml`,
  which never merges. Options compared:
  - *Leave `dev` alone* (dsAnalysis through two releases: `main` 16 commits
    ahead, only `DESCRIPTION`, `NEWS.md` and the `package*.json` differ):
    `dev` shows the old version, and a release pull request conflicts once
    the authors change on `dev`, because `Version:` sits next to
    `Authors@R` in every `DESCRIPTION` (tried in a scratch repository:
    neighbouring lines conflict, one line between them doesn't).
  - *Merge `main` into `dev` by push* (the plan above): an unchecked merge
    result on `dev`, conflicts handled in a script.
  - *Rebase `dev` onto `main`* (the default of
    `@saithodev/semantic-release-backmerge`, last released 2023-11): the
    same as a fast-forward when `dev` hasn't moved; otherwise a force-push,
    new commit IDs, open pull requests into `dev` with foreign commits, the
    bots' "reviewed up to" markers lost.
  - *Squash or rebase-merge for `dev` → `main`:* new commit IDs on `main`,
    the branches apart for good (GitHub's docs warn about squashing
    long-running branches); a squash also hides the commit messages that
    decide the version.
  - *Only the release commit copied to `dev`:* still a push to `dev`,
    duplicate commits, `main` "ahead" forever.
  - **Chosen:** a fast-forward of `dev` by ref update when `dev` has no
    commits of its own (no new commit, refused by GitHub otherwise), else a
    pull request into `dev` from a copy of `main`
    (`bot-suggest/update-dev/<sha>`), merged by a person. Not for
    this repository itself (user, 2026-12-15): it has no `DESCRIPTION`, its
    release only writes `CHANGELOG.md` on `main` (after 48 commits only
    that file differs from `dev`), and the App stays off the bypass list
    of `workflows-dev`. So "strict" stays off here.
- **Drift between the rulesets in GitHub and repo-governance's files:** a
  check (scheduled or with the apply step) that compares the live rules
  (`GET /repos/{owner}/{repo}/rules/branches/{branch}`) with the files and
  reports differences, so a change made by hand doesn't go unnoticed.
