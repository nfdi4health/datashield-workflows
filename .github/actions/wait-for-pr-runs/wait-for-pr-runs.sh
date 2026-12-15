#!/usr/bin/env bash
# Waits until every other workflow run of a pull request's head commit has
# finished, and fails unless all of them went well. A job after it (needs:)
# can then merge the pull request: "everything checks out" without naming
# the checks one by one, and without a workflow having to call the others.
#
# Counted are the runs a pull request event started for HEAD_SHA (of
# PR_NUMBER, if given), the newest run per workflow: a run cancelled because
# a newer one replaced it doesn't count. Left out: the workflow this runs in
# (RUN_ID), which is still running by definition, and runs of other events
# (the push to the head branch ran the same commit before).
#
#   - Waits SETTLE_SECONDS first, then asks every INTERVAL_SECONDS. All runs
#     must be finished in two polls in a row: a workflow adds its later jobs
#     to the same run, so a run counts as a whole, but a run that starts late
#     is given that one more poll.
#   - Fails when a run ended with anything but success, skipped or neutral,
#     when there is no other run at all (nothing was checked), or after
#     TIMEOUT_MINUTES.
#
# Reads the API only. Needs HEAD_SHA, RUN_ID, GH_TOKEN (actions: read) and
# GITHUB_REPOSITORY; optional PR_NUMBER, TIMEOUT_MINUTES (60),
# INTERVAL_SECONDS (30), SETTLE_SECONDS (30).
set -euo pipefail

: "${HEAD_SHA:?the head-sha input is empty}"
: "${RUN_ID:?the run id is empty}"
PR_NUMBER="${PR_NUMBER:-}"
TIMEOUT_MINUTES="${TIMEOUT_MINUTES:-60}"
INTERVAL_SECONDS="${INTERVAL_SECONDS:-30}"
SETTLE_SECONDS="${SETTLE_SECONDS:-30}"

# The other runs to wait for, as a JSON array of {name, status, conclusion,
# url}; fails when GitHub can't be asked.
other_runs() {
  gh api "repos/$GITHUB_REPOSITORY/actions/runs?head_sha=$HEAD_SHA&per_page=100" --paginate \
      --jq '.workflow_runs[] | {id, workflow_id, name, event, status, conclusion, created_at, url: .html_url, prs: [.pull_requests[]?.number]}' \
    | jq -s --arg run "$RUN_ID" --arg pr "$PR_NUMBER" '
        (map(select((.id | tostring) == $run)) | first | .workflow_id) as $own
        | map(select(.event == "pull_request" or .event == "pull_request_target"))
        | map(select((.id | tostring) != $run and ($own == null or .workflow_id != $own)))
        | map(select($pr == "" or (.prs | length) == 0 or any(.prs[]; tostring == $pr)))
        | group_by(.workflow_id) | map(sort_by(.created_at, .id) | last)
        | map({name, status, conclusion: (.conclusion // ""), url})'
}

deadline=$(( $(date +%s) + TIMEOUT_MINUTES * 60 ))
sleep "$SETTLE_SECONDS"
finished_polls=0
runs='[]'
while :; do
  if runs="$(other_runs)"; then
    pending="$(jq -r 'map(select(.status != "completed")) | map(.name) | join(", ")' <<< "$runs")"
    if [ -z "$pending" ]; then
      finished_polls=$((finished_polls + 1))
      [ "$finished_polls" -lt 2 ] || break
    else
      finished_polls=0
      echo "Still running: $pending"
    fi
  else
    finished_polls=0
    pending="(the runs could not be read)"
    echo "The workflow runs could not be read; trying again."
  fi
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "::error::Not finished after $TIMEOUT_MINUTES minutes: $pending."
    exit 1
  fi
  sleep "$INTERVAL_SECONDS"
done

{
  echo "| Workflow | Result |"
  echo "|---|---|"
  jq -r '.[] | "| [\(.name)](\(.url)) | \(.conclusion) |"' <<< "$runs"
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"

if [ "$(jq 'length' <<< "$runs")" = 0 ]; then
  echo "::error::No other workflow run of a pull request was found for ${HEAD_SHA:0:7}: nothing was checked."
  exit 1
fi
failed="$(jq -r 'map(select(.conclusion != "success" and .conclusion != "skipped" and .conclusion != "neutral")) | map("\(.name) (\(.conclusion))") | join(", ")' <<< "$runs")"
if [ -n "$failed" ]; then
  echo "::error::Not every workflow run of ${HEAD_SHA:0:7} went well: $failed."
  exit 1
fi
echo "All $(jq 'length' <<< "$runs") other workflow runs of ${HEAD_SHA:0:7} went well: $(jq -r 'map(.name) | join(", ")' <<< "$runs")."
