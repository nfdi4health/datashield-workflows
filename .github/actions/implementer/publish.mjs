// Turns the agent's result into what the issue shows (dev-notes/
// implementer-plan.md, "Labels and what the issue shows"). Runs on a clean
// machine that never ran the agent: the bundle is only fetched, never checked
// out or run, and the agent's files are only text.

import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { safeText } from "./lib.mjs";
import { deviations, mustFix, readJson } from "./outcome.mjs";

const gitIn = (cwd) => (...args) => execFileSync("git", args, { cwd, encoding: "utf8", maxBuffer: 256 * 1024 * 1024 });

// Disclosure control is decided by people, so these never pass unmarked.
export function reviewChanges(files, diff) {
  const forbidden = files.filter((file) => file.startsWith(".github/"));
  const disclosure = files.filter((file) => file === "inst/DATASHIELD");
  const touchesFilters = diff
    .split("\n")
    .some((line) => /^[-+](?![-+])/.test(line) && /nfilter|privacyLevel|privacyControlLevel/.test(line));
  return { forbidden, needsDisclosureReview: disclosure.length > 0 || touchesFilters };
}

const read = (dir, name) => {
  const file = join(dir, name);
  return existsSync(file) ? readFileSync(file, "utf8").trim() : "";
};

export function readResult(dir) {
  return {
    summary: read(dir, "summary.md"),
    oracle: read(dir, "oracle.md"),
    docs: read(dir, "docs.md"),
    disclosure: read(dir, "review-disclosure.md"),
    deviations: deviations(readJson(join(dir, "review-disclosure.json"), {})),
    checks: read(dir, "checks.md"),
    needsInput: read(dir, "needs-input.md"),
    review: readJson(join(dir, "review-maintainability.json"), {}),
  };
}

// The server package's part of a pair run: the shared reports (summary,
// reviews), with the server's own tests from the spec, documentation note
// and checks (packed as server-*.md).
export function readServerResult(dir) {
  return { ...readResult(dir), oracle: read(dir, "server-oracle.md"), docs: read(dir, "server-docs.md"), checks: read(dir, "server-checks.md") };
}

function openPoints(review) {
  const items = mustFix(review).map((item) => (typeof item === "string" ? item : `${item.file ? `\`${item.file}\`: ` : ""}${item.problem}`));
  const comments = (Array.isArray(review?.comments) ? review.comments : []).map((c) => (typeof c === "string" ? c : c.text ?? JSON.stringify(c)));
  return { items, comments };
}

const section = (title, text) => (text ? [`## ${title}`, "", text, ""] : []);
const bullets = (list) => list.map((x) => `- ${x}`).join("\n");

// What a pull request of a pair run says about its other half. `other`: the
// other pull request's URL ("" while it doesn't exist yet).
export function pairNote({ role, issueRef, other }) {
  const link = other || "follows";
  return role === "server"
    ? `> [!NOTE]\n> **One of two pull requests for ${issueRef}.** This is the server package's part; the client package's part: ${link}. Merge this one first.\n`
    : `> [!NOTE]\n> **One of two pull requests for ${issueRef}.** The server package's part: ${link}. Merge that one first. This pull request's own checks take the server package from where this repository's check installs it (its development branch, or the release \`DESCRIPTION\` names), so tests of the new behaviour fail here until the change has arrived there; re-run them then. The checks listed below ran against the changed server package.\n`;
}

// How to install both halves of a pair run, for trying the change out before
// the server package's part is released: the server package first, then the
// client without upgrading its dependencies (which would bring the released
// server package back).
export function tryOut(parts) {
  const server = parts.find((part) => part.role === "server");
  const client = parts.find((part) => part.role === "main");
  if (!server || !client) return "";
  return [
    "Both parts have to be installed, the server package first:",
    "",
    "```r",
    `remotes::install_github("${server.repository}@${server.branch}")`,
    `remotes::install_github("${client.repository}@${client.branch}", upgrade = "never")`,
    "```",
    "",
    "`upgrade = \"never\"` keeps the second call from replacing the server package with its released version.",
  ].join("\n");
}

// `madeWith`: what built it (release of datashield-workflows, models), so a
// reader can tell later what ran, also behind @main. `issueRef`: how this
// repository refers to the issue (`#7`, or `owner/client#7` from the server
// package of a pair run, whose issue lives in the client repository).
export function pullRequestBody({ issue, failed, needsDisclosureReview, result, runUrl, madeWith = "", issueRef = `#${issue}`, pair = "", install = "" }) {
  const { items, comments } = openPoints(result.review);
  const elsewhere = issueRef !== `#${issue}`;
  return safeText([
    needsDisclosureReview
      ? "> [!WARNING]\n> **Disclosure review needed.** This changes disclosure settings, checks or registered methods. People decide these, so read them line by line.\n"
      : "",
    result.deviations?.length
      ? `> [!WARNING]\n> **Deviates from the approved spec's disclosure choice** (still open after the correction rounds):\n${result.deviations.map((d) => `> - ${d}`).join("\n")}\n`
      : "",
    failed
      ? `> [!CAUTION]\n> **Failed attempt, kept as a draft.** The checks still fail after the correction rounds. See the comment on ${issueRef}.\n`
      : "",
    pair,
    elsewhere
      ? `Refs ${issueRef}. Built by the agent from the approved spec on that issue, which lives in the client package's repository and closes with the client's pull request.`
      : `Refs ${issueRef}. Built by the agent from the approved spec on that issue. Change \`Refs\` to \`Closes\` once the work is done; the issue then closes with the release.`,
    "",
    ...section("Try it out", install),
    ...section("Summary from the agent", result.summary || "The agent left no summary."),
    ...section("Tests from the spec", result.oracle),
    ...section("Documentation", result.docs),
    ...section("Disclosure review", result.disclosure),
    ...section("Open points from the maintainability review", bullets(items)),
    ...section("Comments from the maintainability review", bullets(comments)),
    ...section("Checks", result.checks),
    runUrl ? `Run: ${runUrl}` : "",
    madeWith ? `\n<sub>Made with ${madeWith.replace(/\b([0-9a-f]{7})[0-9a-f]{33}\b/g, "$1")}</sub>` : "",
  ].join("\n").trim());
}

export function failureComment({ reason, result, prUrl, runUrl }) {
  const { items } = openPoints(result.review);
  return safeText([
    `The agent could not finish this issue. ${reason}`,
    "",
    ...section("What it tried", result.summary || "It left no summary."),
    ...section("Checks", result.checks),
    ...section("Open points from the review", bullets(items)),
    [].concat(prUrl).filter(Boolean).length ? `The partial work is in the draft pull request ${[].concat(prUrl).join(" and ")}.` : "Nothing was published.",
    runUrl ? `Run (private): ${runUrl}` : "",
  ].join("\n").trim());
}

export function needsInputComment({ result, label }) {
  return safeText([
    "> [!IMPORTANT]",
    "> **The agent needs a decision before it can go on.**",
    ">",
    ...(result.needsInput || "It didn't say what it needs.").split("\n").map((line) => `> ${line}`),
    "",
    `Answer in a comment; a new triage then updates the spec, and \`${label}\` can be set again.`,
  ].join("\n"));
}

export async function setLabels(api, repository, issue, { add = [], remove = [] }) {
  for (const name of remove) {
    await api(`repos/${repository}/issues/${issue}/labels/${encodeURIComponent(name)}`, { method: "DELETE" });
  }
  if (add.length > 0) await api(`repos/${repository}/issues/${issue}/labels`, { method: "POST", body: { labels: add } });
}

export const comment = (api, repository, issue, body) =>
  api(`repos/${repository}/issues/${issue}/comments`, { method: "POST", body: { body } });

// Fetches the bundle as the branch, rewrites closing keywords in its commit
// messages, and returns what it changes. Run in a checkout of the target
// (`cwd`, else the current directory). `issueRef` (the server package of a
// pair run): the issue lives in another repository, so a bare `#<number>`
// in a commit message, which GitHub would link to this repository's own
// issue of that number, gets that repository's name.
export function prepareBranch({ bundle, branch, base, cwd, issueRef = null }) {
  const git = gitIn(cwd);
  git("fetch", bundle, `HEAD:refs/heads/${branch}`);
  let sed = "sed -E -e 's/\\b([Cc]lose[sd]?|[Ff]ix(e[sd])?|[Rr]esolve[sd]?)(:?[[:space:]]+)(([A-Za-z0-9_.-]+\\/[A-Za-z0-9_.-]+)?#[0-9]+)/refs \\4/g'";
  if (issueRef && /^[0-9]+$/.test(String(issueRef.number)) && /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(issueRef.repository)) {
    sed += ` -e 's,(^|[^A-Za-z0-9_./-])#${issueRef.number}\\b,\\1${issueRef.repository}#${issueRef.number},g'`;
  }
  execFileSync("git", ["filter-branch", "-f", "--msg-filter", sed, `origin/${base}..${branch}`], {
    cwd,
    env: { ...process.env, FILTER_BRANCH_SQUELCH_WARNING: "1" },
    stdio: "ignore",
  });
  const range = `origin/${base}...refs/heads/${branch}`;
  const files = git("diff", "--name-only", range).split("\n").filter(Boolean);
  return reviewChanges(files, git("diff", range));
}

// Publishes one result. Returns what the log records. In a pair run
// (`ctx.server`, with a bundle of its own) the server package's branch and
// pull request come first, then this repository's, each naming the other.
export async function publish(api, ctx) {
  const { repository, issue, branch, base, type, title, labels, outcome, result, runUrl, existingPr, openPullRequest = true, madeWith = "" } = ctx;
  const done = [labels.inProgress, labels.proceed];

  if (outcome.result === "limit") {
    await setLabels(api, repository, issue, { remove: [labels.inProgress] });
    const reset = outcome.resetAt ? new Date(outcome.resetAt) : null;
    const wait = reset ? (reset - ctx.now) / 60000 : Infinity;
    if (reset && wait <= ctx.timerMaxMinutes && ctx.timerEvent) {
      await api(`repos/${repository}/dispatches`, {
        method: "POST",
        body: { event_type: ctx.timerEvent, client_payload: { reset_at: reset.toISOString() } },
      });
      return { result: "limit", paused_until: reset.toISOString(), timer: true };
    }
    return { result: "limit", paused_until: outcome.resetAt, timer: false };
  }

  if (outcome.result === "needs-input") {
    await comment(api, repository, issue, needsInputComment({ result, label: labels.proceed }));
    await setLabels(api, repository, issue, { remove: done, add: [labels.needsInput] });
    return { result: "needs-input" };
  }

  // The parts with work, in publishing order: the server package first.
  const parts = [];
  if (ctx.server?.bundleExists) {
    parts.push({ role: "server", issueRef: `${repository}#${issue}`, ...ctx.server });
  }
  if (ctx.bundleExists) {
    parts.push({ role: "main", issueRef: `#${issue}`, repository, branch, base, existingPr, result, prepare: ctx.prepare, push: ctx.push });
  }
  const both = parts.length === 2;

  let failed = outcome.result !== "completed";
  let reason = outcome.reason;
  const urls = {};
  if (parts.length > 0) {
    for (const part of parts) part.changes = part.prepare();
    const forbidden = parts.flatMap((part) => part.changes.forbidden.map((f) => `\`${part.role === "server" ? `${part.repository}: ` : ""}${f}\``));
    if (forbidden.length > 0) {
      failed = true;
      reason = `Its work changes files it may not change (${forbidden.join(", ")}), so it was not published.`;
    } else {
      for (const part of parts) part.push();
      // Disclosure is one question for both halves of a pair.
      const needsDisclosureReview = parts.some((part) => part.changes.needsDisclosureReview);
      const install = both ? tryOut(parts) : "";
      const bodyOf = (part) => pullRequestBody({
        issue, failed, needsDisclosureReview, result: part.result, runUrl, madeWith, issueRef: part.issueRef, install,
        pair: both ? pairNote({ role: part.role, issueRef: part.issueRef, other: urls[part.role === "server" ? "main" : "server"] ?? "" }) : "",
      });
      // Without a pull request (open-pull-request: false): the branches are
      // pushed, and their comparison links and the report go to the issue.
      if (!openPullRequest) {
        const links = parts.map((part) => `Branch \`${part.branch}\` of ${part.repository} is pushed (no pull request opened): https://github.com/${part.repository}/compare/${part.base}...${part.branch}`);
        await comment(api, repository, issue, `${links.join("\n")}\n\n${pullRequestBody({ issue, failed, needsDisclosureReview, result, runUrl, madeWith, install })}`);
        const labelsNow = failed ? { remove: done, add: [labels.failed] } : { remove: [...done, labels.failed, labels.triaged], add: [labels.completed] };
        await setLabels(api, repository, issue, labelsNow);
        const pushed = { branch: parts.find((part) => part.role === "main")?.branch ?? parts[0].branch };
        return failed ? { result: "failed", reason, ...pushed } : { result: "completed", ...pushed };
      }
      const prTitle = safeText(`${type}: ${title}`).slice(0, 200);
      for (const part of parts) {
        const pull = part.existingPr
          ? await api(`repos/${part.repository}/pulls/${part.existingPr}`, { method: "PATCH", body: { title: prTitle, body: bodyOf(part) } })
          : await api(`repos/${part.repository}/pulls`, { method: "POST", body: { title: prTitle, head: part.branch, base: part.base, draft: failed, body: bodyOf(part) } });
        if (!pull) throw new Error(`The pull request in ${part.repository} could not be created.`);
        // A retry that now succeeds turns the old draft into a normal pull request.
        if (part.existingPr && !failed && pull.node_id) {
          await api("graphql", {
            method: "POST",
            body: { query: "mutation($id: ID!) { markPullRequestReadyForReview(input: {pullRequestId: $id}) { clientMutationId } }", variables: { id: pull.node_id } },
          });
        }
        part.number = pull.number;
        urls[part.role] = pull.html_url;
      }
      // The server's pull request was opened first: now it can name the other.
      if (both) {
        const first = parts[0];
        await api(`repos/${first.repository}/pulls/${first.number}`, { method: "PATCH", body: { body: bodyOf(first) } });
      }
    }
  }
  const prUrls = [urls.server, urls.main].filter(Boolean);
  const logged = { pr: urls.main ?? urls.server ?? "", ...(urls.server ? { server_pr: urls.server } : {}) };

  if (failed) {
    await comment(api, repository, issue, failureComment({ reason, result, prUrl: prUrls, runUrl }));
    await setLabels(api, repository, issue, { remove: done, add: [labels.failed] });
    return { result: "failed", reason, ...logged };
  }
  await comment(api, repository, issue, both
    ? `Pull requests: the server package's part ${urls.server} (merge it first), this repository's part ${urls.main}.`
    : `Pull request: ${prUrls[0]}`);
  // Only now is the triage's `bot-triaged` exchanged for `bot-completed`
  // (user, 2026-11-17): a failed run, a question or a limit keeps it.
  await setLabels(api, repository, issue, { remove: [...done, labels.failed, labels.triaged], add: [labels.completed] });
  return { result: "completed", ...logged };
}
