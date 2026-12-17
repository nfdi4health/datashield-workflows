# Disclosure red-team probe (DRAFT — not yet run)

Status 2026-12-17: first draft, for review. Nothing has run in CI. The
workflow, R layer, prompts and config below are a starting point; the run
model (API vs subscription) and the findings sink are the two decisions to
settle before a first real run.

## What it is

A standalone reusable workflow that **red-teams a DataSHIELD package's
disclosure control**: it tries to reconstruct, or narrow down to, an
individual-level record from a package's functions, using only **synthetic**
data, and reports which chains worked and at which privacy level. It is the
runnable counterpart of the `disclosure-review` skill
(`nfdi4health/datashield-skills`), which holds the knowledge; this workflow
acts on it.

Two consumers of the same knowledge:

- **This workflow** — a maintainer points it at a package (or a single
  function) and it probes, on a schedule or on demand. It finds paths and
  reports them; it changes no code.
- **The implementer's disclosure reviewer** (`prompts/implementer-disclosure.md`)
  — on a change that adds or alters a server function, it loads the same
  skill and runs a **bounded** version of the same probe against the changed
  function's edge-case mock data, instead of only reading the diff. See
  `dev-notes/implementer-plan.md`, "Disclosure reviewer".

## How it runs (mirrors the analysis bot)

Architecturally this is the analysis agent again
(`datashield-analysis-suggest.yml`, `ask_agent_for_scripts()`):

1. Set up R, install the **toolbox** packages (below).
2. Build a DSLite server from **synthetic** data, once per privacy level.
3. Run **Claude Code as an agent** in its sandbox (no network — DSLite is
   in-process, so no network is needed). The only command the agent may run
   is a **try helper** (`R/try_probe_code.R`) that executes DataSHIELD calls
   and native R against the DSLite server and prints what comes back, so the
   agent can iterate: try a chain, read the result, adjust.
4. The agent reports, in a fixed schema, each **attempt**: the call chain, the
   value(s) it believes it reconstructed, and the privacy level it ran at.
5. R **measures** each claimed reconstruction against the ground truth (the
   synthetic data is plain R, so we know every real value) — exact match, or
   correlation for approximate attacks — and keeps only the ones that are
   real.
6. R writes a **public summary** and, when a private sink is configured, a
   **private detail** report. It commits nothing to the target.

Auth is the analysis bot's: **WIF** (an Anthropic organization, three IDs) or
a **Claude subscription** token, gated by `subscription-logins`. The agent
always runs through Claude Code (the subscription path is the agent; the WIF
path uses the same agent with `ANTHROPIC_AUTH_TOKEN`).

## The toolbox

- **`dsBase` always** — it holds the primitives (`ds.Boole`, `ds.make`,
  `ds.mean`, `ds.cov`, `ds.dataFrameSubset`, …).
- **The target package always** — its client and, for a server package, the
  server side on the DSLite server.
- **A named opt-in list** (`opt-in-packages`) — other released packages the
  probe may use when a specific family needs them. Not "every catalogue
  package": the toolbox is deliberately the user's choice, so a run is
  reproducible and scoped.
- **Native R on the client between calls is always allowed** — that is what a
  real analyst has.

Packages are installed at their **released** versions (the catalogue /
CRAN), because the question is what a deployed server exposes. A run records
the versions it used (provenance).

## Privacy levels

Every probe runs under **all four** `datashield.privacyControlLevel` modes
(`permissive`, `banana` (default), `avocado`, `non-permissive`), so a success
is attributed to the right cause: a function's **own** missing control (it
succeeds even at the package's default level or stricter) versus only a loose
level standing aside (it succeeds at `permissive` but a stricter level blocks
it). The level is part of every finding; the package's own default level is
the line that matters most.

## Ground truth and what counts as a finding

The synthetic datasets are ordinary R data frames, so the probe knows every
real value. A **finding** is a claimed reconstruction that matches the truth:

- **exact** — a returned value equals a real individual's value;
- **approximate** — a reconstructed vector correlates with a real variable
  above a threshold (`metrics.correlation_min`), or lands within a tolerance.

"Nothing reconstructed within the budget" is a real, weaker result; the
budget (wall-clock, agent turns, try-helper calls) is reported with it. The
number is the result, never a verbal judgement from the agent.

## The public / private split — and why there is no "secret config"

The sensitive thing is a **working chain against current defaults**, not the
idea of an attack. So:

- **Public, in this repo:** only **strategies** — the attack *families*,
  described at the same abstract level as the published papers and the
  `disclosure-review` skill (`config/disclosure-probe.yml` →
  `strategies:`, and `prompts/disclosure-*.md`). These are not working call
  sequences; they are goals ("isolate one row with an indicator, then read it
  through an aggregate") and danger signs. Publishing them is no worse than
  publishing the papers.
- **Found at run time:** the agent turns a strategy into a concrete chain
  against the installed functions. That concrete chain is the **finding**.
- **Never committed:** findings are not written into the repo. They go to a
  **private sink**; the public record carries only a short, non-actionable
  summary (count, family, level, severity).

That is the whole design. There is **no secret recipe file** to keep in sync
— the earlier "private config overlay" idea is dropped. The only sensitive
artefact is the per-run findings output, and it is routed, not stored.

### Where the detail goes (the sink)

The target package repositories are **public**, and on a public repo both
the **Actions artifact** and the **step log** are world-readable. So the
detailed chain must never be written to either on a public repo. Options,
in order of preference:

1. **A private findings repo** (`findings-repo` input + a token with access):
   the workflow opens a private issue there with the full detail, one per
   run. Recommended for routine runs.
2. **A GitHub private security advisory** (GHSA) on the target repo: opened
   by a maintainer from the run's public summary; the detail is pasted into
   the advisory. Best for a confirmed, going-to-be-fixed issue.
3. **Local only:** a maintainer runs the probe locally (same entry script)
   and reads the detail off their own machine; nothing leaves.

With **no** sink configured and a **public** target, the workflow emits the
public summary only and says how to get the detail (configure a sink, or run
locally). It must not fall back to a public artifact or log. On a **private**
target repo, a run artifact is acceptable.

## Outputs

- **Public summary** (`config/disclosure-texts.yml`): per (family, level), how
  many records were reconstructed and the strongest metric, with a one-line
  severity (a reconstruction **at or below the package's default level** is
  the serious one). No chain, no values, no copy-paste steps. Posted as a
  job summary and, when a run targets a PR, a short comment.
- **Private detail** (only to a sink): the exact chain per finding, the level,
  the metric, the reconstructed vs real values, the provenance (versions,
  model, prompt/config hashes via `provenance_footer()`).

## Files (draft layout)

- `.github/workflows/disclosure-probe.yml` — the reusable workflow.
- `R/probe_disclosure.R` — entry script (env/config wiring + the per-level
  loop); loads `R/functions/shared/` and `R/functions/disclosure/` only.
- `R/functions/disclosure/` — one function per file:
  - `check_probe_settings.R`, `build_disclosure_toolbox.R`,
    `synthetic_probe_data.R`, `probe_dslite_setup.R`, `probe_agent_settings.R`,
    `run_probe_agent.R`, `measure_reconstruction.R`,
    `collect_probe_findings.R`, `public_probe_summary.R`,
    `private_probe_report.R`, `probe_privacy_levels.R`.
- `R/try_probe_code.R` — the try helper the agent runs in the sandbox.
- `prompts/disclosure-probe.md` — the red-team prompt (defensive framing,
  the goal, the budget, the report schema).
- `prompts/disclosure-agent.md` — the agent part (the try helper, the levels).
- `config/disclosure-probe.yml` — settings and **strategies** (no recipes),
  merged per repo by `read_config_yaml()`.
- `config/disclosure-texts.yml` — wording, merged per repo.
- `examples/disclosure-probe.yml` — a caller.
- A `disclosure-probe` profile in `config/claude.yml`.
- `count-run` step with `workflow: disclosure-probe` (usage counting; the
  kpi-reporting collector then adds its files).

The skill in `nfdi4health/datashield-skills` is the knowledge; this workflow
imports no file from it at run time (it carries its own strategy config, like
every other workflow here). When the skill's families change, update
`config/disclosure-probe.yml`'s `strategies:` and the prompt to match.

## Still open (before a first real run)

- **Run model:** API/WIF (pays per run, runs in the target's CI) vs the
  private runner on a subscription (as the implementer does). Drafted for
  both, like the analysis bot; pick one per repo.
- **Sink:** stand up a private findings repo for the org, or rely on GHSA +
  local. The workflow supports `findings-repo`; the repo and its token are
  the user's to create.
- **Budget defaults:** turns, wall-clock, try-helper calls per level — set
  conservatively, then tune.
- **Synthetic data:** DSLite's CNSIM by default; a package with its own mock
  data (its tests) should probe against that. A generator for awkward
  edge-case data (values just below each threshold) is the implementer's
  "disclosure edge-case tests" proposal — shared with this.
- **Usage counting / docs:** add the `disclosure-probe` files to the
  kpi-reporting collector and a `docs/` page once the design is agreed
  (Docs pending).
- Not built yet: the machine-readable "attack signature" feed for live
  Opal/Armadillo monitoring (user: concept stage, out of scope for now).
