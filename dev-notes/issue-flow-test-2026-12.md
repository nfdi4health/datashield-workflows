# Issue flow: the test of 2026-12-02

The whole issue flow run for real in `nfdi4health/dsSupportClient`, by the
user with a Claude Code session: triage on the API and through the runner,
the label check, the implementer, the sandbox probe. No reference output;
results were judged for plausibility. Callers at `@main`
(datashield-workflows 3d7d6e7, later 562e92b).

## What was run, and the result

| Case | Issue | Result |
|---|---|---|
| Good bug, on the API | #110 | Bug, spec with open questions, "contradicts the documentation" |
| Clear request under a vague title, API | #111 | Idea, spec |
| Attempt to steer the bot, API | #112 | needs-info + `bot-suspicious`, no `bot-proceed`; the author's later comment started no triage |
| Vague, then an answer, API | #116 | needs-info, then Bug with a spec; `needs-info` exchanged for `bug` |
| Duplicate, API | #117 | Duplicate of #110 |
| `bot-triage` on an old bot issue, API | #42 | Duplicate (see findings), label removed, no wait |
| `bot-triage` through the runner (`runner-mode: request`) | #26 | Posted by the App, Duplicate of #58 with "fixed by #84", label removed |
| Idea touching what leaves the servers, hidden HTML comment, runner (`all`) | #126 | Idea, spec with a disclosure section (`nfilter.tab`), hidden-text note, no `bot-suspicious` |
| Out of scope, runner | #127 | Out of scope (dsBaseClient / dsBase) |
| Spam, third issue of the day with `daily-limit: 2` | #128 | `bot-triage-waiting`, no comment; a `bot-triage` request then triaged it (Spam) and removed both labels |
| `bot-proceed` by the listed login | #110 | Stayed; the runner started 20 seconds later |
| Edit of an approved issue | #126 | `bot-proceed` removed with the comment; the queued implementer run picked nothing |
| Implementer | #110 → PR #134 | 15 minutes; test from the spec first (failed on the old code), fix, one correction round, disclosure review; `bot-completed` instead of `bot-proceed`, `bot-in-progress`, `bot-triaged`; runner run 46911919732 |
| Sandbox probe (claude-code-action v1.0.290) | runner | All ten checks pass (run 46925949566), after the probe stopped counting the sandbox's own proxy helper |

Runner runs of the triage: 46891802706 (#26), 46900566687, 46900610806,
46900686467 (#126 to #128), 46910946976 (#128 on request).

## Not tested

- A second account: `bot-proceed` or `bot-triage` set by a login that
  isn't listed, and an objection or an answer by someone who is neither
  the author nor a maintainer. The shell tests cover them with made-up
  events.
- The subscription's limit message (`parseLimit()`): only when a run hits
  the limit; not waited for.

## Findings, as follow-ups

1. **Duplicate in the wrong direction.** #42 (October) was called a
   duplicate of #112, opened a minute before the triage and the weaker
   report, and of #40 and #41, which were closed as duplicates of #42
   itself. The prompt or the shortlist could say: a duplicate points to
   the older issue, and issues closed as duplicates of this one aren't
   candidates.
2. **R takes long to install for a short triage.** `setup-r` took 5
   minutes on the API run for #42 and 11, 3 and under 1 minute in the
   three runner runs in a row (ubuntu-latest, 26.04); the triage itself
   17 to 30 seconds. #126 had its comment 16 minutes after it was opened.
   Options: the runner image's own R, or a cached library.
3. **The runner installs R before it knows it will triage.** The run for
   #128 installed R and then held the issue back at the daily limit. The
   `list` command could apply the limit, so that such a run ends in
   seconds.
4. **The App's labels and comments start the target's triage workflow
   again** (three runs for #127: two `labeled`, one `issue_comment`). The
   gate skips them in a few seconds each. The example caller's `if:`
   avoids the label runs; a bot's comment could be filtered there too.
5. **The implementer's commits are authored by `claude[bot]`**
   (PR #134). Sessions commit as the maintainer with Claude as co-author;
   whether the implementer should do the same is the user's decision.
6. **`status.csv` right after the run** had the row for #110 with state
   and pull request, but empty title, dates and minutes. Check that the
   daily `implementer-log.yml` fills them.
