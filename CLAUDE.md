# Project: package-workflows

## WHAT THIS REPO IS
Public, shared GitHub Actions repo used by repos across three GitHub accounts
(personal `FlorianSchw`, and two orgs — `nfdi4health` is one). Holds reusable
`workflow_call` workflows so CI/release/doc-assist logic is written once and
called from thin per-repo "caller" workflow files, rather than copy-pasted
per repo.

**Critical operational fact:** changes here only take effect for callers once
pushed to `main` (or whichever ref a caller pins to). A caller referencing
`@main` picks up the latest commit on next run — there is no separate "deploy"
step. When debugging a caller's behavior, always confirm which commit the
workflow run actually used before assuming a fix did or didn't work; a run
can be stale relative to what's currently on `main` if it started before a
push landed.

**Breaking changes (user, 2026-11-16):** before any commit that marks a
breaking change (`type!:` or a `BREAKING CHANGE:` footer), and before any
change that would break callers or users without such a marker, ask the user
first: what breaks (inputs, arguments, file formats, behaviour), for whom,
and whether a non-breaking way exists (e.g. the old name kept as a
deprecated alias for a while). Applies from now on, not only once releases
exist.

**Test bed:** `nfdi4health/dsSupportClient` (a DataSHIELD client package) is
the live caller used to validate changes before wider rollout.

## LAYOUT

- `.github/workflows/` — reusable workflows:
  - `r-cmd-check.yml` — R CMD check matrix + optional codecov upload.
    Inputs: `os-list`, `r-version-list` (JSON array strings; default
    release + oldrel-1/2), `run-codecov`, `extra-apt-packages`,
    `extra-r-packages` (plain names, `any::` added internally; other pak
    references unchanged, e.g. `pkg=?ignore-before-r=4.6.0`, 2026-12-15),
    `override-r-packages` (2026-12-17, user: a client's pull requests into
    `dev` are checked with the server package's `dev`, not its release, and
    `DESCRIPTION` stays as it is): pak references installed after the
    dependencies, replacing what `DESCRIPTION` brought. Not possible in
    `extra-r-packages`: pak takes one source per package, and a GitHub
    dependency is only met by the same commit
    (`satisfy_remote_github()`). Tried for real in dsBiomarkerClient #14
    (closed trial, ubuntu and windows: dsBiomarker 2.0.0 of `main`
    replaced by an older commit, check green). The callers come after the
    release that holds the input.
  - `package-release.yml` — semantic-release. `dry-run` defaults to `true`
    (user, 2026-12-01, `feat!:`; like `cran-submit.yml`), with a warning on
    every dry run; callers set `dry-run: false` for real releases. Inputs
    `draft-release` (default `true`) and `release-comments` (default `false`,
    "Included in version X." on shipped issues/PRs) adjust the shared
    config's GitHub step (#167, 2026-12-01). `release-branch` (default
    `main`, #202, 2026-12-02): the checkout and, with the shared config,
    semantic-release's `--branches`; an own `.releaserc.json` names its
    branches itself. Where branches are named is listed in
    `docs/branch-protection.qmd#branch-names` (development branch: caller
    inputs `allowed-head`, `branch`, `review-branch`; release branch:
    `release-branch` plus the release trigger's `branches:`). Uses a caller-root
    `.releaserc.json` if present, else this repo's `.releaserc.json`
    from the workflow's own commit. **Breaking footers** (2026-12-15):
    semantic-release takes every line after a `BREAKING CHANGE:` footer
    into the release notes, co-author lines included (see this
    repository's `CHANGELOG.md`), and with that footer in last place git
    no longer reads the lines before it as trailers. So the footer goes
    last, after the co-author lines, written `BREAKING-CHANGE:` (the same
    to semantic-release) with its further lines indented (tested for
    dsSupportClient #141). A commit can be kept out of the notes with the
    preset's `ignoreCommits` (`presetConfig`, a pattern on the message;
    tested, no input for it yet). Pushes with the
    `resolve-push-token` App token → `commit-push-pat` → `GITHUB_TOKEN`.
    The shared config drafts the release and turns off the GitHub
    plugin's comments, labels and failure issue, so the App needs no
    Issues permission. Since 2026-11-12 it also writes the
    release notes into the package's `NEWS.md` (`@semantic-release/changelog`,
    committed with DESCRIPTION), which CRAN shows.
  - `trigger-release-publish.yml` — sends a `repository_dispatch`
    (`event_type: release-publish`) to the caller repo; the caller's own
    workflow listens for it and runs the release.
  - `cran-wait-check.yml`, `cran-submit.yml` — CRAN (2026-11-12, user;
    the check runs in every package's release chain, the submission as a
    dry run after each release in dsAnalysis and the four newer packages;
    dsSupportClient's pull request for it is open, 2026-12-15). The check fails a pull
    request into main while the last CRAN submission (crandb's
    publication date or the newest `cran-*` tag) is less than `min-days`
    (60) ago; label `cran-hotfix` overrides, also when set after a failed check (the
    release trigger example listens to `labeled`, this label only, user
    2026-12-01); never on CRAN passes. The
    submission (after the release, chained with `needs`) builds the
    package, uploads it with `cran-comments.md` through CRAN's form (the
    two steps of `devtools::submit_cran()`, `upload_to_cran()`), tags
    `cran-<version>` (annotated); `dry-run` by default; a version that
    already has its tag is skipped (2026-12-01: a release run that released
    nothing would otherwise resubmit it). The maintainer still
    confirms CRAN's email. Entry scripts `R/check_cran_wait.R`,
    `R/cran_submit.R`, functions `R/functions/cran/`. `r-cmd-check.yml`'s
    `as-cran` input is the matching check.
  - `merge-pull-request.yml` — merges a PR via `gh pr merge`, with
    `GITHUB_TOKEN` (no PAT needed: `release` runs via `needs:`, not a fresh
    `push` event) or, with the optional secrets `app-client-id` /
    `app-private-key` (2026-12-15), as the App, whose merge starts the
    workflows listening for the push or the closed PR; without an App a
    `commit-push-pat` does the same (App → PAT → `GITHUB_TOKEN`, as in
    `package-release.yml`). Only an open
    PR (2026-12-02: a still running run merged its closed PR), and with
    the optional `head-sha` only the commit the checks ran on.
  - `release-update-branch.yml` — after a release, brings the development
    branch in line with the release branch (2026-12-15, user's choice over a
    merge by push and over a rebase; options compared in
    [dev-notes/v1-planning.md](dev-notes/v1-planning.md) §9). A job after
    `release` in the caller's `release-publish.yml`; no checkout. Compares
    the branches (`compare/<branch>...<release-branch>`): nothing to do when
    `dev` holds all of `main`; `main` only ahead: a fast-forward of `dev`
    by ref update (`force: false`, no new commit; on a protected `dev` the
    token must bypass the ruleset: the App is bypass actor on
    repo-governance's `protect-dev`, not on `protect-workflows-dev`);
    diverged or refused: a branch `bot-suggest/update-<branch>/<sha7>` at
    `main`'s commit and a pull request from it into `dev` (a person merges
    it with a merge commit; conflicts are resolved on that branch; the bots
    skip it, the clean-up deletes it). Never merges itself; fails only when
    neither way worked. Token: App, else `commit-push-pat`, else
    `GITHUB_TOKEN`. Logic in the composite action `release-update-branch`,
    tests `tests/shell/test-release-update-branch.sh`. **Ran for real
    2026-12-15** in all six packages (dsSupportClient's 2.0.0, and five
    release chains without a new version): the App fast-forwarded the
    protected `dev` each time, no new commit. The pull request for a
    `dev` that moved on has not run yet. (A caller pinning `@v1` may only
    add a job once a release of this repository holds its workflow, else
    its `release-publish.yml` is invalid and no release runs.)
  - `require-head-branch.yml` — fails a PR whose head branch isn't
    `allowed-head` (e.g. only `dev` may merge into `main`).
  - `create-issue.yml` — opens an issue on check failure from
    `.github/pr-issue-template.md`.
  - `commitlint.yml` — conventional-commit lint using
    `config/commitlint-config.mjs`. Only what versioning needs (user,
    2026-11-11): a known type in lower case and a subject; subject case,
    lengths and blank lines are free. Dependabot's messages are ignored.
  - `authors-suggest.yml` — resolves each PR commit's author to
    their GitHub profile name and credits them in `DESCRIPTION` via a
    `bot-suggest/authors` sub-PR: `aut` if any of their commits changed
    `R/*.R`, else `ctb`; an existing `ctb` is upgraded to `aut`, nobody is
    downgraded or removed, other roles stay. Merge commits don't count.
    Reasons go into the sub-PR body (`suggestion_report.md`). Needs a
    caller trigger on all PRs (no `paths` filter), or tests/docs-only
    contributors are never seen. Bots are skipped per
    `config/bot-authors.yml` (overridable, merged, see `read_config_yaml()`
    below); `uncredited_names` there (`Claude`, `claude[bot]`, 2026-11-09)
    are only never credited — the roxygen/test bots still review their
    commits, unlike `bot_names`. New people: name split by `split_person_name()` (last word +
    particles like `van`/`de` = family; one-word names flagged). Matching
    (`find_author()`): commit e-mail (noreply ignored; e-mails are never
    written) or name ignoring case/accents/punctuation/order; same family +
    initial is only reported as "may already be listed" — in the sub-PR
    body, or via `comment_once()` on the PR if nothing else changed.
    `desc` writes `Authors@R` in its standard (tidyverse) format — a
    hand-formatted field is normalized once; deliberately not customized.
  - `roxygen-suggest.yml`, `test-suggest.yml` — LLM-assisted
    suggestion workflows; see below.
  - `cleanup-suggestion-branch.yml` — on PR close, deletes a `bot-suggest/*`
    or `agent-suggest/*` head branch of the repository itself (not a
    fork's) unless another open PR still uses it, as head or as base
    (2026-12-02: deleting the base of open bot PRs left them orphaned —
    no further workflow, no outcome record, their branch left over); the
    close of the last bot PR into such a branch deletes it too, if it is a
    bot/agent branch whose own PR is closed. Logic in the composite action
    `cleanup-suggestion-branch`, tests `tests/shell/test-cleanup-branch.sh`.
    `agent-suggest/<type>/…`
    (2026-11-09): branches of coding agents, the implementer's and those of
    Claude Code sessions here (e.g. `agent-suggest/feat/…`), which the
    roxygen, test and authors bots do review; on the implementer's
    `agent-suggest/<type>/issue-<n>` they leave out its own commits
    (`datashield-implementer` in `bot_names`), which bring their own tests
    and documentation, and review a person's later commits (user,
    2026-11-13; until then the whole branch was skipped). ~~**Docs
    pending**~~ Done in the docs pass of 2026-11-13: `implementer.qmd`
    (tests from the spec, the documentation step, lints, Follow-ups, the
    `oracle` input), and `suggestions.qmd` with #90 (the implementer's
    commits left out). **Decided (user,
    2026-11-09): Claude Code sessions name every branch
    `agent-suggest/<type>/<topic>`** (type as in Conventional Commits:
    `fix`, `feat`, `ci`, `docs`, …), in this repository and in callers;
    no stacked PRs.
  - `suggestion-choices.yml` — on `pull_request: edited` of a roxygen or
    test bot PR by a person: makes the bot branch match the checkboxes in
    its description (keep, decline, or pick up a not-applied suggestion),
    no Claude call. Entry script `R/apply_suggestion_choices.R`, functions
    in `R/functions/choices/`; design in
    [dev-notes/suggestion-choices.md](dev-notes/suggestion-choices.md).
    On `pull_request: closed` (callers add the type) the job
    `record-outcome` adds the outcome record (v1 item L, 2026-11-12;
    `R/record_suggestion_outcome.R`): a hidden
    `<!-- bot-suggest-outcome: <base64> -->` (gzip-compressed JSON like
    the state, `pack_hidden_json()`, since 2026-12-02) in the PR's own
    description — final box and outcome per suggestion, accepted ones
    edited before merging (both texts, `finding_outcome()`), people's
    review comments on the findings' files (`match_review_comments()`),
    the provenance marker. Collecting only; `outcome_record: false` in
    `config/suggestion-policy.yml` turns it off. It checks out the merge
    commit (merged) or the PR's base commit (closed), not the base branch
    by name (2026-12-03: bot PRs into an agent's branch that was already
    deleted failed at the checkout and got no record, e.g. dsSupportClient
    #123, #125, #131, #132).
  - `workflow-keepalive.yml` — wraps `liskin/gh-workflow-keepalive@v1`
    (user's choice over custom `gh api` code). Inside a reusable workflow
    `GITHUB_WORKFLOW_REF` is the caller's, so it re-enables the calling
    workflow, resetting GitHub's 60-day inactivity timer. Callers add it
    as a job (`if: github.event_name == 'schedule'`) to each scheduled
    workflow.
  - `workflow-graphs.yml` — Mermaid diagrams of the caller's workflows in
    `.github/workflow-graphs/README.md` — high level only: a summary
    table and one diagram per situation (what runs when, what it
    produces, under which condition). Deterministic from the YAML,
    reading called reusable workflows for chains and conditions; what
    workflows produce comes from `config/workflow-outcomes.yml`. Only the
    marked block is replaced. On push /
    manual run: committed directly via `commit-and-push`; on a PR:
    nothing committed, one short comment that it should run on push
    instead (`comment_once()`); the example caller has no PR trigger. Entry
    script `R/workflow_graphs.R`; design in
    [dev-notes/workflow-graphs.md](dev-notes/workflow-graphs.md).
  - `datashield-analysis-suggest.yml` — for DataSHIELD **analysis
    projects** created with dsAnalysis, not packages. On a push that
    changes the analyst's plan (`config/analysis-plan.yml`), it drafts
    `R/NN_*.R` scripts per plan step. Every DataSHIELD call is checked
    against the installed client functions. All scripts run in
    dsAnalysis's testing mode (DSLite + mock data from the plan), with one
    repair round. What passes is proposed via a `bot-suggest/analysis/*`
    PR; scripts the analyst edited are never overwritten. On the subscription only runs
    started by `subscription-logins` draft anything, as in the roxygen
    and test bots (user, 2026-12-02). Default in all three (composite action
    `subscription-gate`, tests `tests/shell/test-subscription-gate.sh`): a
    personal repository's owner, an organization repository's direct
    admins (its creator; not org owners or teams; read with the job's
    token, else the App's; a failed lookup = not allowed). Entry script
    `R/suggest_datashield_analysis.R`, functions in
    `R/functions/analysis/`, settings `config/analysis-suggest.yml`
    (paths, markers, limits, variable types, …), wording
    `config/analysis-texts.yml`, prompts `prompts/analysis-*.md`. A
    project's own copy of either config is merged over the defaults key
    by key (`read_config_yaml()`), like every config file since v1 (before,
    the others replaced the whole file). Adjustments go there rather than into R.
    Model and effort only from the inputs `model` / `effort` over the
    `datashield-analysis` profile (`agent.model` / `agent.effort` removed
    2026-12-02, user); no `max-tokens` input (the agent takes none; the
    engine `calls` uses the profile's `max_tokens`).
    The variables come only from `config/variables.yml` (dsAnalysis's
    `initVariables()`, 2026-11-12, or written by hand; settings
    `paths.variables`, `read_variables_file()`); since 2026-12-01 (user,
    breaking) a plan's own `variables:` section is ignored with a note, and
    roles go into the steps. Its fields are an interface with dsAnalysis.
    **Planned packages** (built 2026-12-01, not yet run for real): the
    pull request has a box per suggested package (`format_package_boxes()`,
    `max_package_boxes`); ticking one (`pull_request: edited`, job `boxes`
    compares the boxes) installs it in DSLite, redrafts the steps whose
    header says "Possible with" it (`step_packages_changed()`), marks
    scripts using it "Needs on the servers" (`uses_package_functions()`),
    and keeps it in the plan's
    `planned-packages` (one bot line, `update_plan_planned_packages()`).
    The studies' packages are declared once (top-level `packages`, plus
    `study-specific-packages` for studies that differ;
    `expand_plan_studies()`, which still reads a study entry with its own
    `packages`); dsAnalysis's `initPlanPackages()` writes them.
    A box run waits `box-wait-minutes` (2) first, job `wait`, restarted by
    each further box change (user, 2026-12-02, after the first real runs
    in `nfdi4health/datashield-analysis-testbed`); the report says so, and
    collapses its long parts (`<details>`: what a suggested package would
    do, why one isn't suggested, limitations per step).
    Design, marker formats and the dsAnalysis checklist are in
    [dev-notes/analysis-suggest.md](dev-notes/analysis-suggest.md).
    **Missing functions** (user, 2026-12-01): a method counts as missing
    only if no catalogue package of any status offers it; `package-status`
    only limits what is suggested, others get their own report list
    (`suggested`).
  - `ds-naming-check.yml`, `ds-naming-apply.yml` — DataSHIELD argument
    naming harmonisation (rules not agreed yet; draft pages
    `docs/ds-naming.qmd`, `docs/ds-naming-rules.qmd` since 2026-11-05). Run from a client package, which checks out its server
    package. Check: rules (`config/ds-argument-rules.yml` for arguments,
    `config/ds-package-rules.yml` for package, function and test file
    names, function files, roxygen tags, required `DESCRIPTION` fields and
    files, and server methods, each merged key by key via `read_config_yaml()`,
    now in `shared/`) + Claude for unclear
    arguments → `.github/ds-naming/transformations.yml` in a review PR,
    people set `status: approved|skip`. Apply (on push of that file):
    approved renames via parse data in code/tests/roxygen/Rd/vignette
    chunks, one `refactor!:` PR per repository. Entry scripts
    `R/check_ds_naming.R`, `R/apply_ds_naming.R`, functions in
    `R/functions/ds-naming/`; generic `propose-branch` action. Design and
    state: [dev-notes/datashield-naming/](dev-notes/datashield-naming/README.md).
  - `issue-triage.yml` — first look at new issues, two Claude calls (a
    cheap shortlist of related issues, Haiku 5.5, profile
    `issue-triage-shortlist`; then the triage, which reads up to
    `max_related_issues` (5) of them in full with their discussion,
    `read_related_issue()`; since 2026-11-09): gate
    (composite action `issue-triage-gate`), wait (`wait-minutes`, default
    10; `concurrency` per issue, so each edit or answering comment restarts
    it; a separate job, so a comment that is ignored cancels nothing), gate
    again,
    `R/triage_issue.R` posts one comment and sets the category's label,
    never the approval label; it never closes an issue. Wording and
    categories `config/issue-triage.yml`, prompt
    `prompts/issue-triage-prompt.md`, functions `R/functions/triage/`. No
    checkout; `issues: write`, `id-token: write`. Claude's fields pass
    `plain_comment_text()`. An issue carrying `bot-suspicious` gets one
    triage only (gate input `suspicious-label`, user 2026-11-09): more
    answers would only give its author more tries; a listed login can still
    ask with `bot-triage`. Hidden text alone sets no label (issue templates'
    HTML comments are hidden text too), and `spam` keeps its repeat (may be
    a vague report, not ill-meant). **Bot issues** (user, 2026-11-11): issues by
    bots listed in the input `triage-bots` (exact logins, e.g. the App's
    `<slug>[bot]`) are triaged like a person's, except those labelled
    `bot-created`; a `bot-triage` request works on any open issue, bots'
    included. The roxygen and test bots open their issues with the App's
    token (step `issue_token`, env `ISSUE_TOKEN`, `post_issue_once()`, falls
    back to `GITHUB_TOKEN`): issues opened with `GITHUB_TOKEN` start no
    workflow, so triage would never see them. `create-issue.yml` stays on
    `GITHUB_TOKEN` (release failures aren't tasks).
  - `issue-triage-runner.yml` — triage on a Claude subscription, called
    from a private runner (2026-12-01): `issue-triage.yml` with
    `runner-repository` hands an issue over after its wait and gate
    (`runner-mode` `all` | `request`); here the composite action
    `issue-triage-runner` works through the started issue and the ones
    labelled `bot-triage-waiting`, checks them again, applies a daily limit
    per target (`daily-limit`, the App's triage comments in 24 hours,
    requests left out), and runs `R/triage_issue.R` through Claude Code
    (`TRIAGE_REPOSITORY`); the App posts. Triage authors are a list since
    then (gate `triage-authors`, `is_triage_comment()`, the implementer's
    `triage-authors`). Tests `tests/shell/test-triage-runner.sh`; docs
    `issue-triage-runner.qmd`. **Ran for real 2026-12-02** in
    dsSupportClient (`request`, then `all`, the daily limit with
    `bot-triage-waiting`), with the rest of the issue flow:
    [dev-notes/issue-flow-test-2026-12.md](dev-notes/issue-flow-test-2026-12.md).
    dsSupportClient is back on the API since 2026-12-15 (user: as the
    other packages; its caller's pull request #144), so no target uses the
    triage runner at the moment.
  - `release-issues.yml` — closes issues with the release that ships
    their fix (2026-11-09, user's design): input `step`. `mark` (caller on
    `pull_request: closed` into `dev`, merged): issues the PR's description
    or commits close (Closes/Fixes/Resolves #n of this repository; GitHub
    ignores these outside the default branch, `Refs` doesn't count) get
    `next-label` (`next-release`) and one comment. `link` (job in the
    release chain before the merge): a marked block of `Closes #n` for every
    issue with that label (open, or closed by hand as completed — its fix
    ships too; not "not planned") in the `dev` → `main` PR's description,
    replaced on each run; none is no failure. Input `branch` (default
    `dev`) for `mark`. `swap` (after the merge job): those issues get
    `released-label` (`released`) instead, and closes those still open
    as completed with one comment: GitHub doesn't close them itself when
    the merge is made with `GITHUB_TOKEN` (dsAnalysis' release test,
    2026-12-02: #95 stayed open after #96's merge, its `Closes #95` in the
    description). link and swap must sit in the
    release chain: `merge-pull-request.yml` merges with `GITHUB_TOKEN`,
    which starts no other workflow. Logic in the composite action
    `release-issues`; no checkout; `issues: write`, `pull-requests:
    write`. Tests `tests/shell/test-release-issues.sh`. Labels are created
    by GitHub on first use; colours belong in repo-governance's
    `labels.json`.
  - `issue-label-check.yml` — first step of the issue flow
    ([dev-notes/issue-agents.md](dev-notes/issue-agents.md)), no Claude:
    on `issues: labeled` removes the approval label (input `approval-label`,
    default `bot-proceed`) set by anyone not in `allowed-logins` (exact
    logins, required since 2026-11-09, no default; access level plays no
    part); on
    `issues: edited` removes it from an issue carrying it, whoever
    edited. One short comment each time. All logic in the composite
    action `issue-label-check`, which reads the event file: no checkout,
    only `issues: write`. With `runner-repository` (2026-11-09), an
    approval that stays starts the implementer's runner (job
    `start-runner`, composite action `dispatch-runner`, secrets
    `app-client-id` / `app-private-key` of the bots' App, which has
    Actions: read and write and is installed on the runner repository —
    one App, no new secrets per repository (user, 2026-11-10) — or
    `dispatch-token`).
  - `implement-issue.yml`, `implementer-timer.yml`, `implementer-log.yml`
    — the implementer, step 3 of the issue flow (built 2026-11-09 on
    `agent-suggest/feat/implementer`; **ran end to end 2026-11-13**:
    dsSupportClient issue #95 → PR #96, runner run 43438424795; decisions in
    [dev-notes/implementer-plan.md](dev-notes/implementer-plan.md)).
    Called from the private runner `FlorianSchw/datashield-agent-runner`
    (subscription token, `concurrency` one run at a time). Jobs `pick`
    (the approved issues are the list: `bot-proceed` without
    `bot-in-progress`, oldest approval first; approval from the timeline,
    spec = newest triage comment, type from the `bug`/`enhancement`
    label; a refused issue loses the label with a comment), `implement`
    (no writing token; claude-code-action with Claude Code's sandbox,
    hosts input `allowed-hosts`; writer, `run-checks.sh` = rcmdcheck,
    maintainability reviewer, up to two correction rounds unrolled in the
    YAML, disclosure reviewer; result as a bundle + text files),
    `publish` (approval checked again; normal PR, or draft for a failed
    attempt; `Refs` only, closing keywords and mentions stripped, also
    from commit messages; labels `bot-completed` / `bot-failed` /
    `bot-needs-input`; `bot-triaged` is exchanged for `bot-completed` only
    then, when the run is done and the pull request open (input
    `triaged-label`, user 2026-11-17: a failed run, a question or a limit
    keeps it); at a subscription limit `bot-in-progress` goes,
    `bot-proceed` stays, and a `repository_dispatch` `implementer-timer`
    to the target starts `implementer-timer.yml` there, which waits until
    the reset), `finish` (event log, then `gh workflow run` of itself for
    the next issue; since 2026-11-20 only while an approved issue is
    waiting, command `waiting`, because the dispatch after the last issue
    cancelled a scheduled run waiting in the runner's shared concurrency
    group; the runner's callers on the subscription also set `queue: max`
    since then, see dev-notes/implementer-plan.md, "Queue"). Log: branch
    `log` of the runner, `events.json`
    append-only (key repository, issue, event, time, actor, label, run),
    `status.csv` rebuilt; `implementer-log.yml` adds timelines and runs
    daily. Logic in the composite action `implementer` (Node,
    `implementer.mjs <command>`), prompts `prompts/implementer-*.md`,
    tests `tests/node/implementer.test.mjs` (`node --test`).
    **Pair runs** (2026-12-17, user, after dsBiomarkerClient #13 was
    refused; **not yet run for real**): a spec whose "Affects" marker says
    `both` changes the client and its server package (`server` in the
    target, else refused) in one run. The server package is `.agent/server`
    with a branch of its own, `agent-suggest/<type>/<client name>-issue-<n>`
    (not `…/issue-<n>`: the server can be a target with an issue of that
    number); the scripts (`run-oracle.sh`, `run-checks.sh`, `run-docs.sh`,
    env `PAIR`) handle it by calling themselves there, and the client is
    checked with the changed server package installed. Two bundles, two
    pull requests (server first, each naming the other, the server's with
    `Refs owner/client#n`); issue, labels, comment and log stay with the
    client. The client's `DESCRIPTION` isn't touched (user, 2026-12-17: no
    pin of the server's branch in `Remotes`), so its own CI fails until
    the server package it installs has the change: the release, or the
    server's `dev` where the client's check uses `r-cmd-check.yml`'s
    `override-r-packages` (the server's pull request is merged first, not
    released first); both pull requests carry a
    section "Try it out" with the two install lines (`tryOut()`). Design:
    dev-notes/implementer-plan.md, "Pair runs"; tests also
    `tests/shell/test-implementer-pair.sh`.
    **Sandbox probe** (`sandbox-probe.yml`; first a one-off test of
    2026-11-16/17, removed afterwards; back for good 2026-12-02, user:
    weekly and by hand from the runner, `examples/sandbox-probe.yml`; ten
    checks, `judge-probe.sh`, tests `tests/shell/test-sandbox-probe.sh`;
    its claude-code-action version must be the implementer's): an agent with the implementer's action and settings ran a probe
    script; the network rules, git and R passed, but claude-code-action's
    token was visible (`GITHUB_TOKEN`, `GH_TOKEN`, and in the remote URL),
    which `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` doesn't remove. Fixed in
    `sandboxSettings()`: `env` blanks both, a `SessionStart` hook
    (`stripGitCredentials`) strips the remote URLs and auth header;
    confirmed by the last run (runner run 44094807375, all eight checks
    pass). claude-code-action 1.0.273+ (Dependabot #133) adds, with
    `allowed_bots`, a credential helper that answers with `$GH_TOKEN`
    (blank there); the hook removes it too (2026-11-18); the probe checks
    for a helper and for a password from `git credential fill` since
    2026-12-02. First runs that day (runner runs 46924778301,
    46925196553): the hook had removed GitHub's helper; the one helper
    found was the sandbox's own, for its proxy
    (`credential.http://127.0.0.1:3128.helper`, scope `command`), so
    loopback helpers are left out of the count.
  - ~~`route-idea.yml`, `literature-watch.yml`, `idea-check.yml`,
    `literature-candidates.yml` and their `*-start.yml`~~ **Moved
    2026-11-19** (user: the hub is the one place ideas are kept, not a
    reusable workflow for other repositories, and this repository was
    getting large) with their actions, R code (`R/functions/literature/`,
    the entry scripts), prompts, config, tests and design notes to
    `nfdi4health/datashield-function-ideas` (its `CLAUDE.md` and
    `dev-notes/hub-design.md`). It uses nothing from here at run time: it
    keeps its own copies (of 2026-11-19) of the Claude call and config
    helpers, `config/claude.yml`'s `default` and `model_rules`,
    `dispatch-runner`, `propose-branch` and the branch clean-up (user:
    "better drift and duplicates than relying on small parts"). A security
    fix to `call_claude_code_tool()`, `claude_code_isolation_args()`,
    `credential_variables()` or `plain_comment_text()` may be needed there
    too. The analysis bot's gap
    links still point to the hub's issue form `analysis-method.yml`.
- This repository's own, non-reusable workflows carry the prefix `REPO-`
  (user, 2026-11-17: upper case, so others see at once in
  `.github/workflows/` which ones aren't reusable). Besides `REPO-ci.yml`,
  `REPO-self-test.yml`, `REPO-publish-docs.yml` and `REPO-collect-usage.yml`: `REPO-smoke-test.yml`
  (real Claude calls, 2026-11-13: `tests/smoke/` runs the roxygen and test
  entry scripts on `tests/fixtures/r-package` through Claude Code on the
  owner's subscription, secret `CLAUDE_CODE_OAUTH_TOKEN`; GitHub answered
  locally, nothing pushed; on PRs into `main`, monthly and by hand;
  `Rscript tests/smoke.R`, skipped without the token), `REPO-pr-checks.yml`
  (commit messages on PRs into dev/main, only `dev` into `main`), `REPO-merge-release-pr.yml`
  (user, 2026-12-15: the `dev` → `main` PR is merged by itself, as in the
  packages; until then by hand. Job `wait`: the composite action
  `wait-for-pr-runs` waits until every other workflow run a pull request
  event started for the head commit has finished, newest run per workflow,
  and fails unless all succeeded or were skipped, so no check is named and
  no workflow calls the others; job `merge`: `merge-pull-request.yml` with
  the App's secrets and `head-sha`, because only a merge by the App starts
  `REPO-release.yml`, `REPO-publish-docs.yml` and the `swap` job. Only
  `dev` of this repository, no drafts: a draft holds a release back. **Ran
  for real 2026-12-15**: #219 was merged by the App about 30 seconds after
  its last check, and the merge started the release (v1.2.0), the docs and
  the `swap` job),
  `REPO-issue-label-check.yml` (calls `issue-label-check.yml`,
  `allowed-logins: FlorianSchw`, no `runner-repository`: no triage here;
  2026-12-02), `REPO-cleanup-agent-branches.yml` (calls `cleanup-suggestion-branch.yml` for
  this repository's own agent branches; "Automatically delete head
  branches" stays off, user 2026-11-09), `REPO-release-issue-labels.yml`
  (calls `release-issues.yml`: `mark` on PRs merged into dev, `link` on the
  dev → main PR, `swap` after its merge; 2026-11-13) and
  `REPO-release.yml` (semantic-release of this repository: `vX.Y.Z`, moving
  `vX`, CHANGELOG.md, config `.github/release/releaserc.json` copied over
  the root `.releaserc.json` in the runner — the root one is the R-package
  default of `package-release.yml`). `REPO-release.yml` only runs once the
  repository variable `RELEASE_ENABLED` is `true` (at v1).
- Branch-protection rulesets (formerly `rulesets/` + `apply-ruleset.yml`)
  now live in a separate private repo.
- `.github/actions/` — composite actions: `anthropic-token` (suggestion
  workflows), `count-run` (usage counting, see below),
  `resolve-suggestion-scope` (roxygen/tests/authors: skip,
  mode and branch from the event; its folder also holds
  `determine-changes.sh`, what is new since the last run, and
  `review-history.sh`, the last review from the run history),
  `resolve-push-token` (also `package-release.yml`),
  `commit-updated-files` (also `authors-suggest.yml`), `commit-and-push`
  (plain commit to the current branch, commit message as input;
  `workflow-graphs.yml`, meant for future generated-file workflows too),
  `issue-label-check` (the logic of the workflow of that name),
  `issue-triage-gate` (whether an issue gets triaged),
  `release-issues` (the logic of the workflow of that name),
  `release-update-branch` (the logic of the workflow of that name),
  `cleanup-suggestion-branch` (the logic of the workflow of that name),
  `implementer` (the implementer's steps that aren't Claude, Node),
  `dispatch-runner` (starts the implementer's runner),
  `wait-for-pr-runs` (waits for the other workflow runs of a PR's head
  commit; `REPO-merge-release-pr.yml`, tests `test-wait-for-pr-runs.sh`),
  `propose-branch` (commit a manifest on top of the checkout, force-push
  a fixed branch, open or update its PR; any checkout incl. a second
  repository; the ds-naming workflows). `resolve-push-token` takes
  `repositories` for a token reaching more repositories of the owner.
- `R/` — entry scripts `suggest_roxygen.R`, `suggest_tests.R`,
  `suggest_authors.R`, `workflow_graphs.R`, `suggest_datashield_analysis.R`,
  `check_ds_naming.R`, `apply_ds_naming.R`, `triage_issue.R`
  (env/config wiring + main loop only) and `R/functions/` (all logic, one
  function per file), split into `shared/` (config/prompt files, GitHub
  API, report layout, reading R files, the Claude call) and one folder per
  workflow: `roxygen/`, `tests/`, `authors/`, `workflow-graphs/`,
  `analysis/`, `ds-naming/`, `triage/`. Each entry script loads only
  `shared/` plus its own folder (`purrr::walk()`), so a function used by
  two workflows must move to `shared/` — no calls across workflow
  folders (checked on the 2026-09-26 split, again 2026-10-04). **One
  deliberate exception:** `apply_suggestion_choices.R` loads `roxygen/`
  and `tests/` too, because it re-applies their suggestions and rebuilds
  their reports with their own functions. No R inlined in workflow
  YAML.
- `config/`, `prompts/` — guidance, prompt templates and
  Claude call settings for the suggestion workflows.
- `dev-notes/` — internal design notes and status per suggestion workflow
  (not published).
- `tests/` — `testthat/` (R
  functions sourced into the global environment by `helper-load.R`;
  Claude and GitHub answered by stand-ins: `local_global_mock()`,
  `run_entry_script_mocked()` with recorded answers from
  `fixtures/claude-answers/`), `shell/test-scope.sh` (stand-ins for
  `gh`/`jq`), `fixtures/` (made-up packages only: `r-package`,
  `ds-client` + `ds-server`), `shell/test-label-check.sh` and
  `shell/test-triage-gate.sh` (stand-in for
  `gh`, needs `jq`). Run by `REPO-ci.yml` with the static checks;
  locally `Rscript tests/testthat.R`, `bash tests/shell/test-scope.sh` and
  `bash tests/shell/test-label-check.sh`, `test-triage-gate.sh` and
  `test-release-issues.sh`, `test-cleanup-branch.sh`, `test-release-update-branch.sh`, `test-implementer-pair.sh`, `node --test tests/node/*.test.mjs`. Locally with `LANG=C.UTF-8` (R stops reading
  files at the first non-ASCII character in the POSIX locale);
  `test-scope.sh` uses its own stand-in `yq` if the installed one isn't
  mikefarah's (2026-12-02).
  `REPO-self-test.yml` (not reusable) runs `roxygen-suggest.yml` and
  `test-suggest.yml` and `authors-suggest.yml` themselves with the input `self-test-fixture:
  r-package` (fixture instead of the caller checkout via
  `tests/self-test/use-fixture.sh`, no token, `CLAUDE_RECORDED_ANSWERS`
  → `use_recorded_answers()`, nothing pushed or counted, results as an
  artifact) and checks them with `tests/self-test/check-results.sh`.
  A change to an entry script or a bot's output should keep
  `test-entry-scripts.R` passing (or update its recorded answers).
  External actions are pinned to commit SHAs with the version as a
  comment; Dependabot updates them — pin new ones the same way.
- **Usage counting:** the Claude-assisted workflows (roxygen, tests,
  analysis scripts, naming check, issue triage and its runner, the
  implementer per issue: `proposed` = pull request opened, `nothing` =
  question or limit, since 2026-12-02) and
  `authors-suggest.yml` end with a "Count this run"
  step — the composite action `count-run` — that downloads one file from
  the `usage-counter` pre-release, `<workflow>-<outcome>-<channel>`
  (outcome proposed / nothing / failed; channel release = a `vX` tag
  points to the commit that ran, dev = `@main` or a branch, i.e.
  development and testing). Anonymous; the download counts are the runs.
  Only these (user's choice: Claude-assisted + authors). `REPO-collect-usage.yml` (not reusable,
  "Usage counter files") keeps the release complete — the files for every
  workflow calling `count-run`, with this repository's own token. The
  daily counts are recorded by the private
  `nfdi4health/datashield-kpi-reporting` (`R/collect_counts.R`, daily
  workflow, `usage.csv` on its `main`), which only reads the public
  release — no credential for this repository there (split, set up
  2026-10-26). The old collector's `usage-data` branch is
  left over: delete it.
  **A new Claude-assisted workflow gets the same last step** (copy it,
  with its own `workflow:` name); the collector adds its files. Design:
  [dev-notes/usage-counting.md](dev-notes/usage-counting.md).
- `docs/` — Quarto site, published to GitHub Pages by `REPO-publish-docs.yml`
  (non-reusable, like `REPO-collect-usage.yml`). **Overhauled 2026-12-02**
  (user: DataSHIELD-centric, two audiences). Sidebar in `docs/_quarto.yml`:
  *Start here* (`getting-started.qmd`: the common parts, explained once —
  `how-it-works.qmd` caller files/versions/settings files/what runs where,
  `github-tokens.qmd` App vs PAT vs `GITHUB_TOKEN` with the App's
  permissions, `claude-setup.qmd` WIF and subscription,
  `branch-protection.qmd` branch model and rulesets), *Package developers*
  (`developers.qmd`: the path and complete setups; `overview.qmd`, Pull
  request bots, Release, Issue flow with `issue-flow.qmd` as the overview:
  both ways side by side, every file, secret and App permission, the case
  without a runner repository), *Analysts* (`analysts.qmd`,
  `datashield-analysis-suggest.qmd`, `analysis-plan.qmd` plan and
  variables, `datashield-analysis-details.qmd` checks and settings),
  *Building blocks* (`building-blocks.qmd`: the generic workflows),
  Roadmap (release notes under `#recent-changes`, "Not yet proven" in line
  with STILL OPEN), *Drafts* (ds-naming) last. One page per workflow; a
  moved page gets `aliases`. Common things are explained only in *Start
  here*: workflow pages link there.
  **Wording (user, 2026-12-02):** the pull request a bot opens is a
  "bot PR" everywhere in the docs (not "suggestion PR" or "sub-PR";
  introduced once in `suggestions.qmd`; workflow, file and branch names
  stay), and the catalogue is the "DataSHIELD package catalogue
  (FederatedMethods/packages)", linked to packages.datashield.org.
  A long
  page gets sub-pages as a nested sidebar section whose `href` is the main
  page: Test suggestions (`test-suggest-review.qmd`,
  `test-suggest-datashield.qmd`), Under the hood
  (`suggestions-internals-roxygen.qmd`, `…-tests.qmd`), Workflow graphs
  (`workflow-graphs-details.qmd`). The main page keeps what a user needs
  to set it up (what it does, example, inputs/secrets/permissions); the
  background goes to sub-pages. Inputs/secrets/permissions tables are
  generated from the workflow YAML by `docs/_shortcodes/workflow.lua`
  (`wf-inputs`, `wf-secrets`, `wf-permissions`); `example` includes a file
  from `examples/` — generic caller files, `@v1` (variants: `*-minimal.yml`,
  `*-subscription.yml`, `datashield-analysis-suggest-wif.yml`,
  `examples/issue-flow/`; shown as tabs). The tables follow
  workflow changes automatically; page prose, examples and
  `docs/roadmap.qmd` are updated in a batched docs pass when the user asks
  — until then, note what's needed under "Docs pending" in STILL OPEN.
  "Under the hood" (`docs/suggestions-internals.qmd` plus its two
  step-by-step sub-pages) has step diagrams and tables of the R functions
  of the roxygen and test workflows, with source links — update them when
  adding, renaming or removing a function
  in `R/functions/shared/`, `roxygen/` or `tests/` (the links include the
  folder) or changing the order of steps. Preview with
  `quarto preview docs` (`.claude/launch.json` has a `docs` entry).

## SUGGESTION WORKFLOWS — shared mechanics

Details per workflow: [dev-notes/roxygen-suggest.md](dev-notes/roxygen-suggest.md),
[dev-notes/test-suggest.md](dev-notes/test-suggest.md).

- **Auth: WIF, no static API key.** The `anthropic-token` action exchanges
  the job's GitHub OIDC token for a short-lived Anthropic token. Nothing
  is hard-coded: callers pass `anthropic-organization-id`,
  `anthropic-service-account-id` and `anthropic-federation-rule-id` as
  required secrets, so any repo can use its own Anthropic org and pay for
  its own usage. Console layout: one **workspace per workflow type**
  (docs, tests), one **service account per repo** (member of both
  workspaces; the Cost page groups by service account), one **federation
  rule per repo × workflow** (`subject_prefix: repo:<owner>/<repo>:*` plus
  a `claims` matcher on `job_workflow_ref`, targeting the repo's service
  account in that workflow's workspace). Because each workflow needs its
  own rule ID, callers map secrets explicitly — not `secrets: inherit`.
  Service accounts and rules come from repo-governance's
  `anthropic/config.json`: its *Anthropic organization* workflow creates
  them and writes the caller secrets into each service account's
  repository: the rule IDs named in `workflow_secrets`, and `ANTHROPIC_ORG_ID`
  / `ANTHROPIC_SVAC_ID` (names in `account_secrets`; repo-governance #19).
  A new repository is one entry there, no secret by hand. All rules use one CEL
  expression: `repository_owner_id`, `repository_id` and
  `claims.job_workflow_ref.startsWith("nfdi4health/datashield-workflows/.github/workflows/<file>@")`.
- **Claude settings:** `config/claude.yml` (not a root `config.yml`: R
  packages using the `config` package often have one, which would override
  it), one `default` profile plus one per
  task (`roxygen-review`, `test-review`, `test-failure-classification`),
  read with `claude_settings(profile)` (default merged with the profile;
  no `config` package, no `R_CONFIG_ACTIVE`). **Inputs per Claude call** (2026-11-09, user): model,
  max-tokens and effort, named after what the call does where a workflow
  has several (`review-*` / `classification-*` in tests, `triage-*` in
  triage; plain `model` / `max-tokens` / `effort` in roxygen and the
  naming check; the analysis bot only `model` / `effort`, since 2026-12-02:
  its agent takes no token limit, and the engine `calls` uses the profile's). Passed as `CLAUDE_MODEL_<PROFILE>`,
  `CLAUDE_MAX_TOKENS_<PROFILE>`, `CLAUDE_EFFORT_<PROFILE>` (profile in
  capitals, `_` for `-`); `claude_settings()` lets them replace the
  profile's, also where no caller checkout exists (triage), and stops on
  an unknown effort. `adapt_to_model()` then fits the profile to the model
  from `model_rules` in `config/claude.yml` (no forced tool choice →
  `auto`; no disabled thinking → adaptive; no server-side fallback →
  dropped with its beta; no effort → dropped), so any model can be named.
  Keep `model_rules` current when models come out. Every Claude call goes through
  `call_claude_tool()` (forced tool call; it sets the tool name from config).
- **Possible bugs -> issues, one rule for both bots** (user, 2026-12-01):
  at the confidence levels of `bug-issue-min-confidence` (input: lowest
  level, `bug_issue_levels()`), else `possible_bugs.open_issue` (high), a
  possible bug gets its own issue with or without a pull request: the test
  bot's per function (`create_bug_issue()`), the roxygen bot's per file
  (`create_roxygen_bug_issue()`, linked from the report; the routing
  fallback leaves those out). Until then the roxygen bot opened none on a
  PR.
- **Provenance** (v1 item K, 2026-11-12): roxygen, test and analysis
  reports end with a small line and a hidden
  `<!-- bot-suggest-provenance: {...} -->` marker — models per profile,
  short hashes of the prompts and merged configs as used, and the
  workflow commit (`.commit`, written by `shared-files`). Recorded on the
  way by `claude_client()`, `read_text_file()` and `read_config_yaml()`
  (`record_provenance()`), written by `provenance_footer()`; read later by
  the outcome record (item L).
- **Claude returns fields, R assembles the output.** Never trust prompt
  wording where a structural constraint (schema field, `maxItems`, enum)
  is possible.
- **Threshold for what gets proposed:** Claude states a reason per change
  from a fixed enum (`suggestion_reasons()`, reasons and their meaning in
  `config/suggestion-policy.yml`), R keeps only the accepted
  ones — the `accept-reasons` input, else those marked `accept: true` in
  the policy file (`accepted_reasons()`) — and adds mechanical
  filters.
  A revisable decision, recorded in
  [dev-notes/suggestion-thresholds.md](dev-notes/suggestion-thresholds.md)
  — update that note when changing it.
- **Where shared files come from:** callers get this repo checked out into
  `.shared-workflows/`. Config files are YAML and read with
  `read_config_yaml("config/x.yml")`: the shared copy with the caller's own
  file at the same path merged over it key by key (`merge_config()`; lists,
  also lists of mappings, replaced as a whole; until 2026-11-13
  `utils::modifyList()`, which ignored a project's list of mappings) — for every config. Prompt templates are still replaced as a whole
  (`resolve_shared_path()`). `bot-authors.yml` is also read by
  `determine-changes.sh`, merged the same way with `yq`.
- **Committing:** scripts write `updated_files.txt`; `commit-updated-files`
  commits exactly those files. `changed` mode (PR or push; what's new
  since the last run, `determine-changes.sh`):
  - **Bot branch:** per-file commits on `bot-suggest/<kind>/<branch with
    / → ->`, opened as a sub-PR *back into that branch*, never committed
    onto it directly, so its author reviews every suggestion.
  - **An open sub-PR is built on:** the branch is merged in with the
    user's version winning, the run's suggestions are added and pushed
    without force. Roxygen and tests (`pr-body-mode: replace`) rebuild
    the description as one merged report; others append theirs. It
    carries a hidden `reviewed up to <sha>` marker (and for roxygen and
    tests the findings, `<!-- bot-suggest-state: … -->`), plus one
    `retry <file>` line per file whose Claude call failed
    (`note_retry_file()` → `retry_files.txt`); `determine-changes.sh`
    checks those again on the next run, even without new commits.
    Temporary API failures are retried within the run (`req_retry()` in
    `call_claude_tool()`); a call that still fails gives a warning
    annotation (`warn_failed_call()`), the job stays green.
    An access token that expires during a long run is renewed once
    (`refresh_anthropic_token()`, from the IDs the workflows pass to the
    R step as `ANTHROPIC_ORG_ID` / `_SERVICE_ACCOUNT_ID` /
    `_FEDERATION_RULE_ID`); the analysis bot blanks them, and GitHub's
    OIDC request variables, for the analyst's scripts.
  - **Rebuilt** (force-push) when none is open, with
    `open-suggestion-pr: replace`, after a history rewrite, or when the
    merge fails.
  - **Link comment** on the originating PR when the sub-PR is newly
    created and `origin-pr-number` is set.

  `all` mode (full review): checks out and scans the `review-branch` (empty: the
  chosen branch on manual runs, `dev` on schedules, since a schedule
  starts on `main`), one commit on `bot-suggest/<kind>-all-<base>-YYYY-MM`,
  force-pushed, plus a PR against the base; a re-run in the same month
  updates that month's open PR instead of failing or duplicating it. In
  both modes only an
  *open* PR counts as existing. `resolve-push-token` provides an App
  token when configured, so the bot's PRs trigger the caller's required
  checks (`GITHUB_TOKEN`-created ones don't) — which is why the
  suggestion jobs skip `bot-suggest/*` head branches, so the bot never
  reviews its own PRs. All `bot-suggest/*` branches are removed by
  `cleanup-suggestion-branch.yml` once their PR is merged or closed.
  **Pitfall:** `actions/checkout` stores `GITHUB_TOKEN` as an extra HTTP
  header (`persist-credentials`) that wins over a token in the remote URL.
  Pushes must reset it (`git -c "http.https://github.com/.extraheader="
  push`, `git_push_with_token()` in `commit-updated-files.sh`), otherwise they go
  out as `github-actions` and the PR's workflows need approval / don't
  run (seen on the force push to dsSupportClient PR #25).

## STILL OPEN

The user-facing subset of this list is published in `docs/roadmap.qmd`
(no internal details: other accounts, dsSupportClient, App specifics).
Update it when an item here is added, changed or done, and delete items
once they are done (the design notes keep the history). Feedback channel:
issues for now (may change — it is named only in `docs/roadmap.qmd#feedback`
and `CONTRIBUTING.md`); no PRs until a branch model and rules exist.

### For v1 (state 2026-12-01)

Everything planned in [dev-notes/v1-planning.md](dev-notes/v1-planning.md)
§1–§6 is built; what is left:
- **Switch on this repository's releases:** the repository variable
  `RELEASE_ENABLED` to `true` (`REPO-release.yml` is skipped until then; no
  `vX` tag exists yet). Examples and docs already pin `@v1` (2026-12-02),
  which only resolves once the tag exists; then callers move to `@v1`.
- **Delete the `usage-data` branch** (the old collector's; counting is in
  `nfdi4health/datashield-kpi-reporting`).
- **Docs:** overhauled 2026-12-02, nothing pending. After the v1 test
  round, check the issue flow page against what ran (the case without a
  runner repository is documented but was never run), and dsAnalysis'
  caller template and README, which still say `@main` and the old
  federation rule claim.

### Built, not yet confirmed in real CI

- Test bot: dropped base-R mocks (Claude wrote none in the real test of
  2026-12-02; the rest of the roxygen and test bots was confirmed then:
  `man/`, bug issues per file and per function, "Hard to test", the run
  against the installed package, deletion notes, cache reads, the
  checkboxes and the outcome record, a full review on the subscription).
- `release-issues.yml`'s `swap` closing the released issues itself
  (2026-12-02, after GitHub left them open). Confirmed that day in
  dsAnalysis' first real release (1.0.0): the version and NEWS.md commit,
  the tag, the release published directly (`draft-release: false`),
  `cran-submit.yml` as a dry run, the wait check failing on a recent
  `cran-*` tag and passing after `cran-hotfix`, `merge-pull-request.yml`
  with `head-sha`. Found on the way: the wait check never read the tags
  (#193), the merge step merged a closed PR (#196), and repo-governance's
  `protect-main-packages` / `protect-main-cran` lacked the App as bypass
  actor, so the release push was rejected (repo-governance #21).
- Analysis bot: the planned-packages boxes (`boxes` job).
- `release-update-branch.yml`: the pull request for a `dev` that moved on
  during the release (tested with a stand-in for `gh` only). The
  fast-forward of a protected `dev` by the App is confirmed (2026-12-15,
  all six packages).
- Implementer: pair runs (client and server package in one run,
  2026-12-17): tested with stand-ins, with real git, and by hand with two
  small R packages; no real run yet (first candidate: dsBiomarkerClient
  #13, once the runner's client targets name their `server`).
- Implementer: the format of Claude Code's limit message (`parseLimit()`,
  only when a run hits the limit; not waited for, user 2026-12-02).
- Issue flow: what needs a second account (the approval or request label
  set by a login that isn't listed, an objection by a third person).
- `workflow-graphs.yml`'s one-line note on pull requests.
- The DataSHIELD naming workflows (see below).

### After v1 (agreed)

- **Fewer checks on pull requests**, above all on `dev` → `main`
  ([dev-notes/v1-planning.md](dev-notes/v1-planning.md) §8).
- **A check that compares the live rulesets with repo-governance's files**
  (§9). This repository's own `dev` is not updated after a release (user,
  2026-12-15): it has no `DESCRIPTION`, its release only writes
  `CHANGELOG.md` on `main`, which nothing on `dev` touches, and the App
  stays off the bypass list of `workflows-dev`. `release-update-branch.yml`
  (above) is for the packages.
- **Refactor agent** (performance, new functions, this repository's
  workflows), [dev-notes/issue-agents.md](dev-notes/issue-agents.md).
- **Suggestion thresholds:** the accept lists are a first guess; tune them
  from the outcome records
  ([dev-notes/suggestion-thresholds.md](dev-notes/suggestion-thresholds.md),
  [dev-notes/feedback-loop.md](dev-notes/feedback-loop.md)).
- **Costs and models:** watch cost per run; compare Opus 5.5 (cheaper,
  `tool_choice_type: auto`), `effort: medium` for tests and Sonnet for the
  failure classification against the current baseline
  ([dev-notes/claude-costs.md](dev-notes/claude-costs.md)).
- **Ubuntu 26.04:** the analysis job and the implementer's `implement` job
  are pinned to `ubuntu-24.04`, because Claude Code's sandbox can't set up
  its user namespace on 26.04 (`apply-seccomp: write /proc/self/setgroups:
  Permission denied`). Find the setting before moving them back. Everything
  else stays on `ubuntu-latest`; if installs get slow, check P3M first.
- **Shared caching for `r-cmd-check.yml`** — flagged, not started.
- **Issue flow, from the test of 2026-12-02** (six follow-ups in
  [dev-notes/issue-flow-test-2026-12.md](dev-notes/issue-flow-test-2026-12.md)):
  a duplicate pointing to the newer issue, R's install time for a
  20-second triage, the runner installing R before the daily limit is
  checked, extra triage runs started by the App's own labels and comments,
  `claude[bot]` as author of the implementer's commits, `status.csv`'s
  empty fields right after a run.
- **Roxygen and test bots through the runner repository** (user,
  2026-12-02: after v1, not breaking: optional inputs only). Sketch in
  [dev-notes/claude-subscription-auth.md](dev-notes/claude-subscription-auth.md),
  "Roxygen and test bots through the runner". Until then dsSupportClient
  and dsAnalysis stay on the API (dsAnalysis' test bot also has a manual
  `subscription` option with the token in the repository).

### Ideas, not decided

- **DataSHIELD argument naming harmonisation** (designed and built
  2026-10-14, tested locally on a fixture pair and on dsBaseClient +
  dsBase v7.0-dev; keep off `docs/roadmap.qmd` until the rules are agreed
  with the DataSHIELD developers in person; draft docs pages and
  `examples/ds-naming-*.yml` since 2026-11-05: update `ds-naming-rules.qmd`
  when the rule files change). Goal: a breaking release with one argument
  name per object class/role across all DataSHIELD packages. Everything is
  in [dev-notes/datashield-naming/](dev-notes/datashield-naming/README.md).
  - **Next:** a real Claude answer and both workflows in CI (a federation
    rule for `ds-naming-check.yml`, the App on client and server repo of
    the same owner); `propose-branch` (push + PR) is untested.
  - **Not built:** Claude on vignette prose (advisory), a throwaway
    DataSHIELD stack in CI, deprecation shims, function renames and
    argument reordering (reported only), `@param` texts from `param_doc`.
  - **Decided:** class names without `.name` suffix (`df`, not `df.name`);
    test files `test-[<category>[_<category>]-]<target>[-<variant>].R`.
  - **Coordinate first:** dsBase/Client v7.0-dev already renames arguments
    (`xvect` → `x`, `x` → `x.name`, `classConsistencyCheck`).
  - **Second idea:** functions taking one vector should accept several
    columns or a selector.
- **Implementer:** new functions and design notes (user: another day);
  disclosure edge-case tests (proposed 2026-11-30: awkward mock data below
  each threshold, run by the disclosure reviewer;
  dev-notes/implementer-plan.md, "Proposal: disclosure edge-case tests").
- **Analysis bot:** later stages (models, figures/tables; `model:` steps
  from an R template), a test repository for its real runs.
- **Learning from what users keep:** signals → thresholds → a reviewed
  per-repository "house style" file (after the outcome records).
- Internal only — keep these off `docs/roadmap.qmd` (user's decision):
  - **Name of a generated DSLite setup file:** `setup.R` if none exists,
    else `setup-dslite.R` (must start with `setup` for testthat to run
    it). Revisit after colleagues' feedback.
  - **Authors:** no login → name mapping file unless wrongly split or
    differing profile names become a real problem. Later option: a minimum
    change size for `aut`, and `Co-authored-by:` trailers.
  - **README update workflow:** keeps a package's README up to date —
    scope to be clarified.
  - **Several functions per `.R` file** (e.g. `utils.R`): skipped (user,
    2026-10-01). `parse_r_file()` only takes the first function. If
    revisited: review only the changed functions in PR/push runs, write
    blocks back bottom-up, undocumented internal helpers (`@noRd` or skip),
    shared docs (`@rdname`/`@describeIn`), tests per function.
