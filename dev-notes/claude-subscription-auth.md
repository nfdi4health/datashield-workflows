# Claude Pro/Max subscriptions instead of WIF

Question (2026-10-14, user): can users run the Claude-assisted workflows on
their own Claude Pro/Max subscription instead of setting up Workload
Identity Federation?

**State: nothing built.** Terms checked 2026-10-16 (below): API with WIF for everything others trigger; the user's own subscription, from a central private repo, for the agents only the user triggers.

## Why it doesn't work as built

Every Claude call goes to the Messages API (`call_claude_tool()`, raw HTTP),
which is billed through a Console organization. A Pro/Max subscription
covers the Claude apps and Claude Code. Its CI token (`claude setup-token`,
used by `anthropics/claude-code-action`) is meant for Claude Code, not for
direct API calls, and as far as known Anthropic's terms don't allow using
subscription credentials that way. Check the current terms before building
anything on it.

## Terms check (2026-10-16, Anthropic's own pages)

Sources: [Claude Code legal and compliance](https://code.claude.com/docs/en/legal-and-compliance),
[Claude Code GitHub Actions](https://code.claude.com/docs/en/github-actions),
[pricing](https://claude.com/pricing).

- **Which terms:** Free, Pro and Max run under the Consumer Terms; Team,
  Enterprise and the API under the Commercial Terms.
- **OAuth (subscription) login** is meant for "ordinary use of Claude
  Code and other native Anthropic applications"; Pro/Max limits assume
  "ordinary, individual usage". Developers building products or services
  (incl. the Agent SDK) must use API keys; routing requests through
  Free/Pro/Max credentials on behalf of others is not permitted.
- **claude-code-action** accepts a subscription token
  (`CLAUDE_CODE_OAUTH_TOKEN`, Pro/Max/Team/Enterprise), but for a secret
  shared across repositories the docs recommend an API key, "since an
  OAuth token is tied to the subscription of the person who ran
  `claude setup-token`". It also supports **workload identity federation
  natively** (`anthropic_federation_rule_id`,
  `anthropic_organization_id`, …) — the same setup as our bots.
- **Prices (2026-10-16):** Pro $17–20/month; Max from $100; Team standard
  seat $20–25, premium seat $100–125 (2–150 seats); Enterprise
  $20/seat plus usage at API rates (20 seats minimum). All plans have
  five-hour and weekly limits; usage beyond them is billed at API rates.

**Conclusion (corrected after the user's context, 2026-10-16):**
- **Triggered by others** (triage, spec review, the existing bots): API
  with WIF; every owner pays through its own Anthropic organization.
- **Triggered only by the user** (implementer, researcher, refactor
  agent): the user's own subscription via claude-code-action is fine.
  The legal page explicitly allows "an end user … signing in to the
  unmodified Claude Code binary with their own Claude subscription";
  non-commercial, no product or service, nobody else's requests on the
  token, the user decides every run — like pasting an issue into Claude
  Code by hand, only on a runner.
- **Model training (consumer terms):** the target repositories are
  public GPL-3 code and public issues, so the "Help improve Claude"
  setting matters little; checked by the user.
- **Where the token lives:** a **central private repository** of the
  user's (not yet created), the only place with the token. A
  `bot-proceed` in a target repo only sends a `repository_dispatch`;
  the central repo verifies through the API that the label was set by
  the user, checks out the target repo, runs the agent, and opens the PR
  there (App or PAT). A changed workflow in a target repo can't reach
  the token, so no environment approval click is needed.
- **One queue across repositories:** GitHub `concurrency` only works
  within one repo; the central repo has one group, so one agent runs at
  a time (shared five-hour/weekly limits). A group keeps only one
  pending run, so each run works through all approved, not yet done
  items (a work list), and a replaced trigger loses nothing.
- **Token upkeep:** one token in one place; renewal comes up when the
  implementer is built (remind the user then).

## Options considered

1. **Plain API key as an alternative to WIF** (optional
   `anthropic-api-key` secret, used when the three WIF IDs are missing).
   Small change, but still Console billing and a long-lived secret.
   **Not wanted (user, 2026-10-14).**
2. **Run the Claude step through Claude Code** (`claude -p` or
   claude-code-action with the user's `CLAUDE_CODE_OAUTH_TOKEN`). The only
   route a subscription could pay for. Not now, because of the loss of
   control below, a second code path in every Claude-assisted workflow, and
   runs counting against the subscription's usage limits (a sweep can stop
   halfway).

## What "less control" means

R would no longer make one exact request per function with a structured
answer. It would hand a task to an agent that decides how to work on it.

- **Guaranteed structure:** today a forced tool call with our schema
  (enums for reasons, categories and confidence, item limits), enforced by
  the API; "Claude returns fields, R assembles the output" rests on that.
  Claude Code can be asked for JSON, newer versions take a schema, but the
  answer is checked after the agent's work. A violation means a retry or a
  lost function, not a guaranteed shape.
- **What Claude sees:** today R assembles the context exactly (function,
  tests, support files, earlier findings; e.g. `01_DS_Login.R` is never
  sent). Claude Code starts with its own system prompt, loads the
  repository's `CLAUDE.md`, can read any file in the checkout and, unless
  locked down, run commands. The checkout holds the caller's code,
  `.Renviron`-style files and token variables. It would need a strict list
  of allowed tools, no Bash and a cleaned environment; even then we only
  restrict what the agent does, we no longer decide it.
- **Per-task settings** (`config/claude.yml`): model per task, adaptive
  thinking with effort, `max_tokens`, server-side fallback, our cache
  breakpoint at `<!-- per function -->`, clean errors on `max_tokens` and
  `refusal`. Model and roughly effort remain settable; cache breakpoints and
  fallback don't. The models available depend on the user's plan.
- **Cost and runtime:** today one call per function (a few with the failure
  classification). An agent takes a varying number of turns (reading files,
  trying things), so tokens and runtime vary unless capped with a maximum
  number of turns; on a subscription that eats into limits the job can't see.
- **Measuring:** `log_claude_usage()` logs input, cache and output tokens
  per call, which the cost pass ([claude-costs.md](claude-costs.md)) and the
  cache check rely on. Claude Code reports per session; on a subscription
  the cost isn't visible at all.
- **Error handling:** our retry rules, token renewal and one warning
  annotation per failed function (job stays green) would become "the CLI
  exited non-zero", with Claude Code's own retries underneath.

**Conclusion:** for roxygen, tests and naming, where R builds the output
from small validated fields, the precision comes from the narrow, fully
controlled call. An agent run would give that up. Open-ended tasks such as
the analysis scripts would suit an agent better, if this is ever revisited.

## Subscription pathway (2026-11-12, user: before v1)

Revisited: the earlier "API for everything others trigger" still holds,
but many callers have one person who triggers everything — an analysis
project, a package without collaborators. For them the WIF setup
(Console organization, service account, federation rules, three secrets)
is out of proportion to a Pro/Max subscription they already have.

**Principle: one definition of the Claude work, two transports.**
A task = prompt template + tool schema + profile (`config/claude.yml`).
Both transports read the same; nothing about the task is duplicated.

- **`api`** (today): `call_claude_tool()` → Messages API, token from WIF.
- **`claude-code`** (new): the same assembled prompt and schema handed to
  the unmodified Claude Code binary in print mode, locked down so it
  behaves like one call: no tools, no settings or `CLAUDE.md` loaded, an
  empty working directory, one turn, the answer as JSON checked against
  the schema. Flags to verify against the current CLI docs before
  building (`--tools`, `--setting-sources`, `--max-turns`, structured
  output / `--json-schema`, `--model`, effort). `call_claude_tool()` gets
  a backend switch; the callers of it don't change.

**What carries over, what doesn't:**
- Exact context: yes — no tools means Claude sees only what R sends, like
  today.
- Structure: checked after the answer, with one retry — the path that
  already exists for models without a forced tool choice
  (`tool_choice_type: auto`).
- Model: yes, within the plan. Effort: probably. Cache breakpoints,
  server-side fallback, our own retry rules: no. Token usage: from the
  CLI's JSON output where present; cost is not visible on a subscription.
- Long runs (sweeps, many functions) hit the five-hour limit; the run
  should stop cleanly and leave a `retry` note, as for a failed call.

**Workflow side:** secrets either the three WIF IDs or
`claude-code-oauth-token`; the auth step picks the transport by which is
set (the WIF secrets become optional — not breaking). Usage counting gets
the transport as a dimension.

**Terms guardrail** (re-check the current pages before building): only the
token owner's own use. On the subscription transport the bot runs only for
events by listed logins (an input, default: the repository owner); others'
PRs get no run. Forks never see secrets anyway.

**Agents and skills (the overlap):** the same rule — prompts, schemas and
guidance live once (here), local Claude Code skills and the workflows read
them. A prerequisite: the tool schemas are built in R today; moving them
into files (e.g. `schemas/*.yml`) lets non-R consumers use them.

### Built (2026-11-12, branch `agent-suggest/feat/subscription-transport`)

- `call_claude_tool()` switches to `call_claude_code_tool()` when
  `CLAUDE_CODE_OAUTH_TOKEN` is set and the run has no API token: Claude
  Code 2.1.312 with `--bare --tools "" --json-schema` (the tool's schema,
  strict as for the API), `--max-turns 3`, the profile's model and effort,
  in an empty temporary folder, with only its own credential. The prompt
  goes as one text (no cache marker). `read_claude_code_result()`,
  `log_claude_code_usage()`.
- `roxygen-suggest.yml`, `test-suggest.yml`: secret
  `claude-code-oauth-token`, the WIF secrets optional (with both, WIF is
  used); input `subscription-logins` — a run started by anyone else is
  skipped with a notice. Default (2026-12-02, user; composite action
  `subscription-gate`, also in the analysis bot): a personal repository's
  owner; an organization repository's direct admin collaborators
  (`collaborators?affiliation=direct&permission=admin`: its creator, not
  the organization's owners or teams unless added by name), read with
  the job's `GITHUB_TOKEN`, else the App's token; a failed lookup means not
  allowed. Side effects: a later direct admin qualifies too; the creator
  stops qualifying when their direct access goes. Not yet run in an
  organization's repository. Claude Code is
  installed only for such runs.
- The analysis agent (item O) uses the same `read_claude_code_result()`
  and `log_claude_code_usage()`; its own `read_agent_result()` is gone.
- Not yet run for real.

## Triage on the subscription, through the runner (plan, 2026-11-30)

**Built 2026-12-01** (branch `agent-suggest/feat/triage-runner`, tested with
stand-ins, not yet run for real); details under "Built" below. The user chose this way (b) over a subscription token in every
target repository (a), on 2026-11-30: triage is the last bot of the issue
flow that can only use the API (the naming check too, still a draft).

**An option of the reusable workflows, not a policy** (user, 2026-12-01):
the subscription path is offered either way; each maintainer decides how
their runner uses it. Two modes, chosen in the target's caller:

- `all`: every issue the gate lets through is triaged in the runner, as
  today on the API (answers, `needs-info` re-runs, `bot-triage` requests
  included). No labels to set by hand.
- `request`: only `bot-triage` by a listed login goes to the runner; the
  rest stays on WIF if the caller has its secrets, else untriaged.

Without `runner-repository` nothing changes (WIF). Not breaking.

**Terms: the maintainer's call, stated in the docs.** The terms check above
(2026-10-16) put triage under "triggered by others". The user's view
(2026-12-01): the maintainer is the one who benefits; triage does work they
would otherwise do by hand, as reading an issue with Claude Code would.
Against it: an outsider's issue starts the run and gets the answer, and the
terms speak of "ordinary, individual usage" and not routing others'
requests through a subscription. Not settled here. The docs page should say
plainly that a subscription is personal, link the current terms, and leave
`all` vs `request` to the maintainer; the daily limit caps what outsiders
can start. Re-read the terms when building.

**Shape:**
- Target: `issue-triage.yml` gets `runner-repository`, `runner-mode`
  (`all` | `request`) and the App secrets, as `issue-label-check.yml` has.
  The gate and the wait stay in the target (so an edit still restarts the
  wait); after the second gate a qualifying run sends a `workflow_dispatch`
  to the runner (`dispatch-runner`, inputs `repository`, `issue`) instead of
  calling Claude.
- Runner: a caller `triage-issue.yml` in the group `claude-subscription`
  with `queue: max`; it calls a reusable workflow here that runs the gate
  once more and the same `R/triage_issue.R` (same prompts, config and
  schemas) through `call_claude_code_tool()`, then posts with the App's
  token.
- A daily limit **per target repository** (user, 2026-12-01): triage runs
  in 24 hours, counted from the triage comments' marker in that repository;
  re-runs count, a listed login's `bot-triage` doesn't; `0` = none. Input
  `daily-limit` on the runner's caller as the default, overridable per
  target in `targets` (`{"owner/pkg": {"daily-limit": 5}}`). So a flood in
  one repository doesn't hold back the others; the subscription's total is
  at most the sum over the targets. Held-back issues wait for the next run
  (a daily run in the runner, as the idea check has) and get a warning
  annotation there. RepositoryOverview's Claude-runs page counts the runs.
- Slower than today's triage when the queue is busy (a literature watch
  can hold it back for an hour or more).

**Built (2026-12-01):**
- `issue-triage.yml`: inputs `runner-repository`, `runner-mode`
  (`all` | `request`), `runner-workflow`, `runner-ref`; secrets
  `app-client-id` / `app-private-key`; the Anthropic secrets optional. A
  step `route` (runner | api | none) after the second gate; `runner` starts
  the runner (`dispatch-runner`, fields repository, issue, request,
  requested-at) and leaves the request label for the runner. The gate job
  learns the App's login (`app-slug`) so its triages count
  (`triage-authors`).
- `issue-triage-runner.yml` + composite action `issue-triage-runner`
  (`list` / `run`): the work list (started issue + `bot-triage-waiting`
  issues), the checks, the daily limit per target (`daily-limit`, per
  target in `targets`), `max-per-run`; R/triage_issue.R with
  `TRIAGE_REPOSITORY`, `TRIAGE_REQUEST` (second marker
  `<!-- bot-triage-request -->`, left out of the limit), Claude Code 2.1.312.
- Triage authors are a list everywhere: the gate (`TRIAGE_AUTHORS`),
  `is_triage_comment()` / `triage_authors()` in R, the implementer's
  `triage-authors` (now a list).
- Tests: `tests/shell/test-triage-runner.sh` (22), gate (2 new), testthat
  (2 new), node (1 new). Docs: `issue-triage-runner.qmd`, examples.
- A failed triage (most often the subscription's usage limit) gets the
  waiting label once and stops the run, the rest of the list gets it too;
  a second failure removes it (no daily retries of a lasting failure).
- Not yet run: the dispatch from a target, the App's comment, the waiting
  label in a real repository (repo-governance's `labels.json` should get
  `bot-triage-waiting`).

## Roxygen and test bots through the runner (plan, after v1)

User, 2026-12-02: wanted, but after v1. Not breaking: everything is
optional inputs; a caller without them works as now. Sketch:

- **Target** (`roxygen-suggest.yml`, `test-suggest.yml`): new inputs
  `runner-repository`, `runner-workflow`, `runner-ref`. Scope, checkout and
  `determine-changes.sh` run here as now (they need this repository's run
  history). Then a route step like triage's: actor in
  `subscription-logins` → hand over; else the API if its secrets are set;
  else not reviewed. The hand-over is one JSON input (`handover`):
  repository, kind, branch, mode, files, sub-branch, reviewed and base
  revision, rebuild, PR number, actor, and the target's settings
  (`toJSON(inputs)`: datashield-type, accept-reasons, models, …), sent
  with `dispatch-runner`. "Record review" runs here at the hand-over; the
  usage count is the runner's.
- **Runner**: the same reusable workflows with `handover` set: no scope
  resolution, an App token for the target (contents, pull requests,
  issues: write), checkout of the target's branch (commit-updated-files
  needs a named branch), the R scripts and `commit-updated-files.sh` with
  the target's name instead of `GITHUB_REPOSITORY` (`TARGET_REPOSITORY`,
  only these three places use it), settings from the hand-over. A caller
  file in the runner (`bot-suggest-runner.yml`, workflow_dispatch input
  `handover`, a job per kind) in the `claude-subscription` group with
  `queue: max`: a full review (1.5 h for dsAnalysis' 41 files) holds up
  triage and the implementer meanwhile.
- **Open:** a hand-over whose runner run fails is recorded as reviewed in
  the target (the next PR push still reviews its own commits; a manual
  run catches up). The runner as the package repository itself works too,
  but is the same as the direct subscription that exists already (token in
  a repository others can push to).

