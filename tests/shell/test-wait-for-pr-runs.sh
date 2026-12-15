#!/usr/bin/env bash
# shellcheck disable=SC2319  # `[ ... ]; check ... $?` is the style of this file
# Tests for .github/actions/wait-for-pr-runs/, with a stand-in for `gh` that
# answers each poll from the next file. Needs jq.
#   bash tests/shell/test-wait-for-pr-runs.sh
# Prints one line per test and exits non-zero if any failed.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ACTION="$ROOT/.github/actions/wait-for-pr-runs"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
BIN="$WORK/bin"
mkdir -p "$BIN"
command -v jq > /dev/null || { echo "FAIL jq is needed"; exit 1; }

passed=0
failed=0
check() {  # check <name> <condition result>
  if [ "$2" = 0 ]; then echo "ok   $1"; passed=$((passed + 1)); else echo "FAIL $1"; failed=$((failed + 1)); fi
}

# gh: the n-th call is answered from $WORK/poll-<n> (one run per line, as
# `gh api --paginate --jq` prints them); after the last file, that one
# again. A file holding only "error" makes the call fail.
cat > "$BIN/gh" <<STANDIN
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/calls"
n=\$(wc -l < "$WORK/calls")
while [ "\$n" -gt 1 ] && [ ! -f "$WORK/poll-\$n" ]; do n=\$((n - 1)); done
[ "\$(cat "$WORK/poll-\$n")" != error ] || { echo "HTTP 502" >&2; exit 1; }
cat "$WORK/poll-\$n"
STANDIN
chmod +x "$BIN/gh"

OWN=100   # this run's id; its workflow is 1
# r <id> <workflow id> <name> <status> [conclusion] [event] [created] [pr]
r() {
  jq -cn --argjson id "$1" --argjson wf "$2" --arg name "$3" --arg status "$4" --arg conclusion "${5:-}" \
    --arg event "${6:-pull_request}" --arg created "${7:-2026-12-15T10:00:00Z}" --arg pr "${8:-7}" \
    '{id: $id, workflow_id: $wf, name: $name, event: $event, status: $status,
      conclusion: (if $conclusion == "" then null else $conclusion end), created_at: $created,
      url: "https://example.org/\($id)", prs: (if $pr == "" then [] else [($pr | tonumber)] end)}'
}
own() { r "$OWN" 1 "Merge release PR" in_progress; }
reset() { rm -f "$WORK"/poll-* "$WORK/calls"; : > "$WORK/calls"; : > "$WORK/summary"; }
# run [timeout minutes] [pr number]
run() {
  (cd "$WORK" && PATH="$BIN:$PATH" GITHUB_REPOSITORY=me/pkg GITHUB_STEP_SUMMARY="$WORK/summary" \
    HEAD_SHA=abc1234def RUN_ID="$OWN" PR_NUMBER="${2-7}" TIMEOUT_MINUTES="${1:-1}" INTERVAL_SECONDS=0 SETTLE_SECONDS=0 \
    bash "$ACTION/wait-for-pr-runs.sh" > "$WORK/out.txt" 2>&1)
}
said() { grep -qF -- "$1" "$WORK/out.txt"; }
polls() { wc -l < "$WORK/calls"; }

# --- all went well -----------------------------------------------------------

reset; { own; r 1 2 CI completed success; r 2 3 "PR checks" completed success; r 3 4 "Release issues" completed skipped; } > "$WORK/poll-1"
run; status=$?
[ "$status" = 0 ] && said "All 3 other workflow runs"; check "all finished and green: passes" $?
[ "$(polls)" = 2 ]; check "finished runs are read twice before they count" $?
grep -qF "actions/runs?head_sha=abc1234def" "$WORK/calls"; check "the runs of the head commit are asked for" $?
grep -qF "| [CI](https://example.org/1) | success |" "$WORK/summary"; check "the runs are listed in the summary" $?

reset; { own; r 1 2 CI in_progress; r 2 3 "PR checks" completed success; } > "$WORK/poll-1"
{ own; r 1 2 CI in_progress; r 2 3 "PR checks" completed success; } > "$WORK/poll-2"
{ own; r 1 2 CI completed success; r 2 3 "PR checks" completed success; } > "$WORK/poll-3"
run; status=$?
[ "$status" = 0 ] && [ "$(polls)" = 4 ] && said "Still running: CI"; check "a running workflow is waited for" $?

reset; { own; r 1 2 CI completed success; } > "$WORK/poll-1"
{ own; r 1 2 CI completed success; r 2 3 "Smoke test" queued; } > "$WORK/poll-2"
{ own; r 1 2 CI completed success; r 2 3 "Smoke test" completed success; } > "$WORK/poll-3"
run; status=$?
[ "$status" = 0 ] && said "All 2 other workflow runs"; check "a run that starts late is still waited for" $?

# --- what counts -------------------------------------------------------------

reset; { own; r 99 1 "Merge release PR" completed cancelled; r 1 2 CI completed success; } > "$WORK/poll-1"
run; status=$?
[ "$status" = 0 ] && said "All 1 other workflow runs"; check "an earlier run of this workflow itself doesn't count" $?

reset; { own; r 1 2 CI completed cancelled pull_request 2026-12-15T10:00:00Z; r 5 2 CI completed success pull_request 2026-12-15T10:05:00Z; } > "$WORK/poll-1"
run; status=$?
[ "$status" = 0 ]; check "a cancelled run replaced by a newer one of the same workflow doesn't count" $?

reset; { own; r 1 2 CI completed success pull_request 2026-12-15T10:00:00Z; r 5 2 CI completed failure pull_request 2026-12-15T10:05:00Z; } > "$WORK/poll-1"
run; status=$?
[ "$status" != 0 ]; check "the newest run of a workflow decides, also when it failed" $?

reset; { own; r 1 2 CI completed failure push; r 2 3 "PR checks" completed success; } > "$WORK/poll-1"
run; status=$?
[ "$status" = 0 ] && said "All 1 other workflow runs"; check "runs of other events are left out" $?

reset; { own; r 1 2 CI completed failure pull_request 2026-12-15T10:00:00Z 8; r 2 3 "PR checks" completed success; r 3 4 Docs completed success pull_request 2026-12-15T10:00:00Z ""; } > "$WORK/poll-1"
run; status=$?
[ "$status" = 0 ] && said "All 2 other workflow runs"; check "runs of another pull request with the same commit are left out" $?
run 1 ""; status=$?
[ "$status" != 0 ]; check "without a pull request number every pull request run counts" $?

# --- not merged --------------------------------------------------------------

reset; { own; r 1 2 CI completed failure; r 2 3 "PR checks" completed success; r 3 4 "Smoke test" completed cancelled; } > "$WORK/poll-1"
run; status=$?
[ "$status" != 0 ] && said "::error::" && said "CI (failure), Smoke test (cancelled)"; check "a failed or cancelled run: fails and names them" $?

reset; { own; r 1 2 CI completed action_required; } > "$WORK/poll-1"
run; status=$?
[ "$status" != 0 ]; check "a run waiting for approval is no success" $?

reset; own > "$WORK/poll-1"
run; status=$?
[ "$status" != 0 ] && said "nothing was checked"; check "no other run at all: fails" $?

reset; { own; r 1 2 CI in_progress; } > "$WORK/poll-1"
run 0; status=$?
[ "$status" != 0 ] && said "Not finished after 0 minutes: CI"; check "still running at the time limit: fails and names them" $?

reset; echo error > "$WORK/poll-1"; { own; r 1 2 CI completed success; } > "$WORK/poll-2"
run; status=$?
[ "$status" = 0 ] && [ "$(polls)" = 3 ]; check "a failed API call is tried again" $?

reset; echo error > "$WORK/poll-1"
run 0; status=$?
[ "$status" != 0 ] && said "could not be read"; check "the API never answers: fails at the time limit" $?

echo
echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
