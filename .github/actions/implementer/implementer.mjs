#!/usr/bin/env node
// Entry point of the implementer's steps: node implementer.mjs <command>.
// Settings come from the environment (set by implement-issue.yml), never
// from issue text. See dev-notes/implementer-plan.md.

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { Refusal, githubApi, labelNames, parseTargets, splitLogins, writeOutputs } from "./lib.mjs";
import { countWaiting, parseRequest, pickNext, verifyIssue } from "./queue.mjs";
import { finalOutcome, nextRound, readExecution, readJson, splitDisclosureReview } from "./outcome.mjs";
import { publish, readResult, readServerResult, prepareBranch, setLabels } from "./publish.mjs";
import { appendToLog, collectEvents, collectRuns, readEvents } from "./log.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const env = process.env;

export function config(e = env) {
  return {
    labels: labelNames(e),
    allowedLogins: splitLogins(e.ALLOWED_LOGINS),
    triageAuthor: splitLogins(e.TRIAGE_AUTHOR || "github-actions[bot]"),
    specCategories: splitLogins(e.SPEC_CATEGORIES || "bug idea"),
    typeLabels: JSON.parse(e.TYPE_LABELS || '{"enhancement":"feat","bug":"fix"}'),
    issueTypes: JSON.parse(e.ISSUE_TYPES || '{"Feature":"feat","Bug":"fix"}'),
    openPullRequest: e.OPEN_PULL_REQUEST !== "false",
    branchPrefix: e.BRANCH_PREFIX || "agent-suggest/",
  };
}

// A pair run: the spec needs a change in the server package too
// (`.agent/server`, checked out on a branch of its own).
const pairRun = (e = env) => e.PAIR === "true" && Boolean(e.SERVER);

// The last run_end of the log decides whether the runner is paused.
export function pausedUntil(events, now = new Date()) {
  const last = events.filter((e) => e.event === "run_end").at(-1);
  if (last?.result !== "limit" || !last.paused_until) return "";
  return new Date(last.paused_until) > now ? last.paused_until : "";
}

// Prompt templates live in this repository's prompts/; {{NAME}} is replaced.
export function fillPrompt(template, values) {
  return template.replace(/\{\{([A-Z_]+)\}\}/g, (match, name) => (name in values ? String(values[name]) : match));
}

// A pair run changes the client package (the current directory) and its
// server package (`.agent/server`, a git repository of its own) in one run:
// the notes tell each agent where the second half is and how to reach it.
export function pairNotes(e) {
  if (e.PAIR !== "true" || !e.SERVER) return null;
  const server = e.SERVER;
  const ref = `Refs ${e.REPOSITORY}#${e.ISSUE}`;
  const git = "`git -C .agent/server add …` and `git -C .agent/server commit …` (`status`, `diff`, `log`, `show` and `restore` work the same way)";
  return {
    writer: [
      `**Two packages.** The spec needs changes in this package and in its server package \`${server}\`, which is checked out in \`.agent/server\` on a branch of its own.`,
      `It is a separate git repository: change its files there and commit them there with ${git}; nothing under \`.agent/\` belongs to this package's repository.`,
      `Every rule above holds for both packages, and the server package's own \`CLAUDE.md\` and conventions hold for its part. In the server package's commit messages, refer to the issue as \`${ref}\`.`,
      "To test this package against your server change, install the server package into the library in the working folder first: `R CMD INSTALL --library=.agent/library .agent/server` (again after each server change).",
      "The checks do the same: R CMD check of the server package, then of this package with the changed server package installed.",
      "One `.agent/summary.md` covers both packages: say per package what changed. If it turns out that only one of the two needs a change, change only that one and say so in the summary.",
    ].join(" "),
    oracle: [
      `**Two packages.** The spec needs changes in this package and in its server package \`${server}\`, checked out in \`.agent/server\` (a separate git repository).`,
      "Write tests for both, each the way that package's tests are written: this package's under `tests/testthat/`, the server package's under `.agent/server/tests/testthat/`.",
      `Commit the server package's tests in its own repository with ${git}, as \`test: …\` with \`${ref}\`. There too, change nothing outside \`tests/\`.`,
      "This package's tests can only reach a new server function once it exists, so they fail for now.",
    ].join(" "),
    docs: [
      `**Two packages.** The change also touches the server package \`${server}\` in \`.agent/server\` (a separate git repository): \`git -C .agent/server diff origin/${e.SERVER_BRANCH}...HEAD\`.`,
      "Bring its documentation up to date the same way: only `#'` lines in `.agent/server/R/`, then `roxygen2::roxygenise(\".agent/server\")`.",
      `Commit there with ${git}, as \`docs: …\` with \`${ref}\`.`,
    ].join(" "),
    review: `This change also changes the server package \`${server}\`, a separate git repository in \`.agent/server\`: its part is \`git -C .agent/server diff origin/${e.SERVER_BRANCH}...HEAD\`. Both parts are one change: review them together, the server part first.`,
  };
}

export function promptValues(e) {
  const round = Number(e.ROUND || 0);
  const pair = pairNotes(e);
  const disclosureScope = round === 0
    ? "This is the first review of the change."
    : "This is the re-check after the correction rounds: your earlier review is `.agent/review-disclosure.md`, its deviations `.agent/review-disclosure.json`. Check whether each deviation is fixed (keep it in `deviations` if not), and update the review to the code as it is now.";
  const serverScope = round === 0 ? `origin/${e.SERVER_BRANCH}...HEAD` : `${e.SERVER_SINCE}..HEAD`;
  const scope = (round === 0
    ? `Review the whole change: \`git diff origin/${e.BASE}...HEAD\`.`
    : `This is the check after correction round ${round}: review only the fixes, \`git diff ${e.SINCE}..HEAD\`, and whether the \`must_fix\` points of the previous review (\`.agent/review-maintainability.json\`) are fixed. Points still open stay in \`must_fix\`.`)
    + (pair
      ? ` The change spans two packages: the server package \`${e.SERVER}\` is a separate git repository in \`.agent/server\`, and its part is \`git -C .agent/server diff ${serverScope}\`. Review both parts, each against its own package's conventions, and name the server package's files with the prefix \`.agent/server/\`.`
      : "");
  const server = pair
    ? pair.writer
    : e.SERVER
      ? `The server package \`${e.SERVER}\` is checked out read-only in \`.agent/server\`. If the change needs a change there too, stop and ask (\`.agent/needs-input.md\`): the approved spec covers this package only.`
      : "";
  return {
    ROUND: round, BASE: e.BASE ?? "", SINCE: e.SINCE ?? "", SCOPE: scope, DISCLOSURE_SCOPE: disclosureScope, SERVER: server, TYPE_NOTE: e.TYPE_NOTE ?? "",
    ORACLE: oracleNote(e.oracle, pair ? e.serverOracle : null),
    PAIR_TESTS: pair?.oracle ?? "", PAIR_DOCS: pair?.docs ?? "", PAIR_REVIEW: pair?.review ?? "",
  };
}

// The tests a separate agent wrote from the spec before the writer started
// (run-oracle.sh, .agent/oracle.json): the writer makes them pass and never
// changes them.
export function oracleNote(oracle, serverOracle = null) {
  const parts = [[oracle, ""], [serverOracle, ".agent/server/"]].filter(([o]) => o?.sha && Array.isArray(o.files) && o.files.length > 0);
  if (parts.length === 0) return "";
  const described = parts.map(([o, prefix]) =>
    `${o.files.map((f) => `\`${prefix}${f}\``).join(", ")} (commit ${o.sha.slice(0, 7)}; ${o.failing} of ${o.tests} failed on the code as it was)`).join("; ");
  return [
    `**Tests from the spec.** Before you started, a separate agent wrote tests from the spec alone: ${described}, see \`.agent/oracle.md\`${serverOracle ? " and `.agent/server/.agent/oracle.md`" : ""}.`,
    "Make them pass. Don't change, delete or skip them: if you think one is wrong, leave it as it is and explain why under **Tests I disagree with** in your summary; a person decides. Add your own tests as usual.",
  ].join(" ");
}

// The maintainability reviewer answers with JSON, perhaps in a code fence or
// with a sentence around it; anything unreadable becomes a comment, never a
// must-fix point.
export function parseReview(text) {
  const raw = String(text ?? "");
  const start = raw.indexOf("{");
  const end = raw.lastIndexOf("}");
  if (start >= 0 && end > start) {
    try {
      const review = JSON.parse(raw.slice(start, end + 1));
      return {
        must_fix: Array.isArray(review.must_fix) ? review.must_fix : [],
        comments: Array.isArray(review.comments) ? review.comments : [],
      };
    } catch {
      // fall through
    }
  }
  return { must_fix: [], comments: raw.trim() ? [`The reviewer's answer was not valid JSON: ${raw.trim().slice(0, 500)}`] : [] };
}

// Before the agent's first command: no token left in a git remote's URL
// or in an auth header of the checkout. claude-code-action writes its
// GitHub token into the remote URL; nothing in the agent's job pushes (the
// result leaves as a bundle), so the remote needs none.
export const stripGitCredentials =
  "for r in $(git remote 2>/dev/null); do git remote set-url \"$r\" \"$(git remote get-url \"$r\" | sed -E 's#://[^/@]+@#://#')\"; done; " +
  "git config --local --unset-all http.https://github.com/.extraheader 2>/dev/null; " +
  "git config --local --unset-all credential.https://github.com.helper 2>/dev/null; true";

// claude-code-action 1.0.273+ (with allowed_bots) also sets a credential
// helper that answers with $GH_TOKEN; `env` below blanks that, and the hook
// removes the helper too, so git in the agent's shell has no way to the token.
// Claude Code's settings for the agents: the sandbox (only the listed
// hosts), and no GitHub token where the agent's commands could read it.
// claude-code-action passes its token to Claude Code as GITHUB_TOKEN and
// GH_TOKEN, which CLAUDE_CODE_SUBPROCESS_ENV_SCRUB doesn't remove (the
// sandbox probe, 2026-11-17); `env` blanks them for the session.
export function sandboxSettings(hosts) {
  return {
    sandbox: {
      enabled: true,
      failIfUnavailable: true,
      allowUnsandboxedCommands: false,
      network: { allowedDomains: splitLogins(hosts) },
    },
    env: { GITHUB_TOKEN: "", GH_TOKEN: "" },
    hooks: { SessionStart: [{ hooks: [{ type: "command", command: stripGitCredentials }] }] },
  };
}

const commands = {
  async pick() {
    const cfg = config();
    const targets = parseTargets(env.TARGETS);
    if (env.LOG_BRANCH && env.LOG_REPOSITORY) {
      const until = pausedUntil(await readEvents(githubApi(env.LOG_TOKEN), env.LOG_REPOSITORY, env.LOG_BRANCH).catch(() => []));
      if (until) {
        console.log(`Paused until ${until} (subscription limit).`);
        return writeOutputs({ found: "false", paused_until: until });
      }
    }
    const api = githubApi(env.GH_TOKEN);
    const requested = env.REQUEST_REPOSITORY ? { repository: env.REQUEST_REPOSITORY, issue: env.REQUEST_ISSUE } : null;
    const next = await pickNext(api, cfg, targets, requested);
    if (!next) {
      console.log("No approved issue is waiting.");
      return writeOutputs({ found: "false" });
    }
    writeFileSync(env.SPEC_FILE, next.spec);
    await setLabels(api, next.repository, next.issue, { remove: [cfg.labels.failed, cfg.labels.needsInput], add: [cfg.labels.inProgress] });
    console.log(`Working on ${next.repository}#${next.issue}.`);
    const { repository, owner, name, issue, base, setup, server, serverBranch, type, typeNote, branch, sha, existingPr } = next;
    // The last line: a pair run (the spec says both packages), with the
    // server package's branch and an earlier draft there.
    return writeOutputs({
      found: "true", repository, owner, name, issue, base, setup, server, server_branch: serverBranch,
      type, type_note: typeNote, branch, spec_sha: sha, existing_pr: existingPr,
      server_name: server.split("/")[1] ?? "", pair: String(next.pair), server_work_branch: next.serverWorkBranch, existing_server_pr: next.existingServerPr,
    });
  },

  // Again before publishing: a label removed or a spec edited during the run stops here.
  async verify() {
    const cfg = config();
    const request = parseRequest(parseTargets(env.TARGETS), env.REQUEST_REPOSITORY, env.REQUEST_ISSUE);
    const verified = await verifyIssue(githubApi(env.GH_TOKEN), cfg, request);
    if (verified.sha !== env.EXPECTED_SPEC_SHA) throw new Refusal("The spec changed while the agent was working.");
    await writeOutputs({ title: verified.title.replace(/\s+/g, " ") });
  },

  async prompt() {
    const template = readFileSync(join(here, "..", "..", "..", "prompts", `implementer-${env.PROMPT}.md`), "utf8");
    const values = promptValues({ ...env, oracle: readJson(".agent/oracle.json", null), serverOracle: readJson(".agent/server/.agent/oracle.json", null) });
    await writeOutputs({ text: fillPrompt(template, values) });
  },

  async settings() {
    writeFileSync(env.SETTINGS_FILE, JSON.stringify(sandboxSettings(env.ALLOWED_HOSTS)));
  },

  // A reviewer only reads; its final answer is the review, saved here.
  async "save-review"() {
    const { text } = readExecution(env.EXECUTION_FILE);
    if (env.ROLE === "disclosure") {
      const { markdown, deviations } = splitDisclosureReview(text);
      writeFileSync(".agent/review-disclosure.md", `${markdown}\n`);
      writeFileSync(".agent/review-disclosure.json", `${JSON.stringify({ deviations })}\n`);
      return;
    }
    writeFileSync(".agent/review-maintainability.json", `${JSON.stringify(parseReview(text))}\n`);
  },

  async round() {
    const again = nextRound({
      checks: readJson(".agent/checks.json", {}),
      review: readJson(".agent/review-maintainability.json", {}),
      disclosure: readJson(".agent/review-disclosure.json", {}),
      round: Number(env.ROUND),
      maxRounds: Number(env.MAX_ROUNDS),
    });
    const head = (dir) => execFileSync("git", ["-C", dir, "rev-parse", "HEAD"], { encoding: "utf8" }).trim();
    await writeOutputs({ again: String(again), head: head("."), server_head: pairRun() ? head(".agent/server") : "" });
  },

  async outcome() {
    const steps = Object.entries(JSON.parse(env.STEPS || "{}"))
      .filter(([id]) => /^(oracle|writer|maintainability|disclosure|roxygen)(\d+|-recheck)?$/.test(id))
      .map(([id, s]) => ({ role: id.replace(/(\d+|-recheck)$/, ""), ran: s.outcome !== "skipped", conclusion: s.outcome, executionFile: s.outputs?.execution_file }));
    const commits = (dir, base) => Number(execFileSync("git", ["-C", dir, "rev-list", "--count", `origin/${base}..HEAD`], { encoding: "utf8" }));
    const hasCommits = commits(".", env.BASE) > 0 || (pairRun() && commits(".agent/server", env.SERVER_BRANCH) > 0);
    const outcome = finalOutcome({
      steps,
      checks: existsSync(".agent/checks.json") ? readJson(".agent/checks.json", {}) : null,
      needsInput: existsSync(".agent/needs-input.md"),
      hasCommits,
    });
    outcome.rounds = Number(env.ROUNDS_USED || 0);
    writeFileSync(join(env.OUT, "outcome.json"), JSON.stringify(outcome));
    console.log(`Outcome: ${outcome.result}. ${outcome.reason}`);
  },

  async publish() {
    const cfg = config();
    const out = env.OUT;
    const outcome = readJson(join(out, "outcome.json"), { result: "failed", reason: "The agent's job ended without a result." });
    const bundle = join(out, "agent.bundle");
    // The token goes into the URL of this one push; the checkout keeps none.
    const push = (repository, branch, cwd) => () => execFileSync("git", ["push", "--force", `https://x-access-token:${env.GH_TOKEN}@github.com/${repository}.git`,
      `refs/heads/${branch}:refs/heads/${branch}`], { cwd, stdio: ["ignore", "inherit", "inherit"] });
    // A pair run: the server package's part, from its own bundle, in its own checkout (SERVER_DIR).
    const serverBundle = join(out, "server.bundle");
    const server = env.PAIR === "true" && env.SERVER && env.SERVER_DIR
      ? {
        repository: env.SERVER, branch: env.SERVER_WORK_BRANCH, base: env.SERVER_BRANCH, existingPr: env.EXISTING_SERVER_PR,
        bundleExists: existsSync(serverBundle), result: readServerResult(out),
        prepare: () => prepareBranch({ bundle: serverBundle, branch: env.SERVER_WORK_BRANCH, base: env.SERVER_BRANCH, cwd: env.SERVER_DIR, issueRef: { number: env.REQUEST_ISSUE, repository: env.REQUEST_REPOSITORY } }),
        push: push(env.SERVER, env.SERVER_WORK_BRANCH, env.SERVER_DIR),
      }
      : null;
    const logged = await publish(githubApi(env.GH_TOKEN), {
      repository: env.REQUEST_REPOSITORY, issue: env.REQUEST_ISSUE, branch: env.BRANCH, base: env.BASE, type: env.TYPE,
      title: env.TITLE, labels: cfg.labels, outcome, result: readResult(out), runUrl: env.RUN_URL, existingPr: env.EXISTING_PR, madeWith: env.MADE_WITH || "",
      openPullRequest: cfg.openPullRequest,
      now: new Date(), timerEvent: env.TIMER_EVENT, timerMaxMinutes: Number(env.TIMER_MAX_MINUTES || 345),
      bundleExists: existsSync(bundle),
      prepare: () => prepareBranch({ bundle, branch: env.BRANCH, base: env.BASE }),
      push: push(env.REQUEST_REPOSITORY, env.BRANCH, undefined),
      server,
    });
    await writeOutputs({ result: logged.result, reason: logged.reason ?? outcome.reason ?? "", pr: logged.pr ?? "", server_pr: logged.server_pr ?? "", paused_until: logged.paused_until ?? "", rounds: outcome.rounds ?? 0 });
  },

  // A run that ended without publishing must not leave the issue marked as running.
  async cleanup() {
    const cfg = config();
    const api = githubApi(env.GH_TOKEN);
    await setLabels(api, env.REQUEST_REPOSITORY, env.REQUEST_ISSUE, { remove: [cfg.labels.inProgress] });
    await api(`repos/${env.REQUEST_REPOSITORY}/issues/${env.REQUEST_ISSUE}/comments`, {
      method: "POST",
      body: { body: `The agent's run ended without a result. \`${cfg.labels.proceed}\` stays, so the issue is tried again with the next start.${env.RUN_URL ? `\n\nRun (private): ${env.RUN_URL}` : ""}` },
    });
  },

  // At the end of a run: whether an approved issue is waiting. Only then
  // is the next run started (implement-issue.yml, job `finish`), so a run
  // that would find nothing doesn't take a place in the caller's queue.
  async waiting() {
    const count = await countWaiting(githubApi(env.GH_TOKEN), config(), parseTargets(env.TARGETS));
    console.log(count ? `${count} approved issue(s) waiting.` : "No approved issue is waiting.");
    await writeOutputs({ waiting: String(count > 0) });
  },

  async "log-run"() {
    const cfg = config();
    const event = {
      repository: env.REQUEST_REPOSITORY, issue: Number(env.REQUEST_ISSUE), event: "run_end", time: new Date().toISOString(),
      run_id: env.GITHUB_RUN_ID, source: "runner", result: env.RESULT || "failed", reason: env.REASON ?? "", pr: env.PR ?? "",
      rounds: Number(env.ROUNDS || 0), paused_until: env.PAUSED_UNTIL ?? "",
      // A pair run: the pull request in the server package's repository.
      ...(env.SERVER_PR ? { server_pr: env.SERVER_PR } : {}),
    };
    await appendToLog(githubApi(env.LOG_TOKEN), env.LOG_REPOSITORY, env.LOG_BRANCH, [event], { labels: cfg.labels, allowedLogins: cfg.allowedLogins });
  },

  async "log-update"() {
    const cfg = config();
    const targets = parseTargets(env.TARGETS);
    const logApi = githubApi(env.LOG_TOKEN);
    const existing = await readEvents(logApi, env.LOG_REPOSITORY, env.LOG_BRANCH);
    const flowLabels = [...Object.values(cfg.labels), "bot-triaged", ...splitLogins(env.RELEASE_LABELS || "next-release released")];
    const fromTargets = await collectEvents(githubApi(env.GH_TOKEN), { targets, labels: cfg.labels, flowLabels, existing, typeLabels: cfg.typeLabels, branchPrefix: cfg.branchPrefix });
    const fromRuns = env.RUNNER_WORKFLOW ? await collectRuns(logApi, { runnerRepo: env.LOG_REPOSITORY, runnerWorkflow: env.RUNNER_WORKFLOW, existing }) : [];
    const added = await appendToLog(logApi, env.LOG_REPOSITORY, env.LOG_BRANCH, [...fromTargets, ...fromRuns], { labels: cfg.labels, allowedLogins: cfg.allowedLogins });
    console.log(`${added} new event(s) logged.`);
  },
};

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const command = commands[process.argv[2]];
  if (!command) {
    console.error(`Unknown command: ${process.argv[2]}`);
    process.exit(1);
  }
  try {
    await command();
  } catch (error) {
    if (error instanceof Refusal) {
      console.error(`Refused: ${error.message}`);
      await writeOutputs({ refused: error.message });
    }
    throw error;
  }
}
