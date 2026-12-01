#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2319  # $(...) in single quotes is meant
# literally; `[ ... ]; check ... $?` is the style of this file
# Tests for .github/actions/issue-triage-runner/, with a stand-in for `gh`
# and a stand-in triage. Needs jq.
#   bash tests/shell/test-triage-runner.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/.github/actions/issue-triage-runner/issue-triage-runner.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
BIN="$WORK/bin"
mkdir -p "$BIN"
command -v jq > /dev/null || { echo "FAIL jq is needed"; exit 1; }

passed=0
failed=0
check() { if [ "$2" = 0 ]; then echo "ok   $1"; passed=$((passed + 1)); else echo "FAIL $1"; failed=$((failed + 1)); fi; }

# gh: answers from files in $WORK; label changes are written to calls.txt.
cat > "$BIN/gh" <<STANDIN
#!/usr/bin/env bash
args="\$*"
case "\$args" in
  *"-X DELETE"*) echo "remove \${args##*/}" >> "$WORK/calls.txt" ;;
  *"-X POST"*) echo "add \${args##*=}" >> "$WORK/calls.txt" ;;
  *"issues?state=open"*) cat "$WORK/waiting.json" ;;
  *"issues/comments?since"*) cat "$WORK/recent.json" ;;
  *"/events"*) cat "$WORK/events.json" ;;
  *"/comments"*) cat "$WORK/comments.json" ;;
  *"/issues/"*) n="\${args##*/}"; if [ -f "$WORK/issue-\$n.json" ]; then cat "$WORK/issue-\$n.json"; else cat "$WORK/issue.json"; fi ;;
esac
STANDIN
chmod +x "$BIN/gh"

reset() {
  : > "$WORK/calls.txt"; : > "$WORK/triaged.txt"; : > "$WORK/out.txt"
  echo '[]' > "$WORK/waiting.json"; echo '[]' > "$WORK/recent.json"; echo '[]' > "$WORK/events.json"; echo '[]' > "$WORK/comments.json"
  rm -f "$WORK"/issue-*.json
  issue
}
issue() {  # issue [state] [labels as JSON array]
  jq -n --arg state "${1:-open}" --argjson labels "${2:-[]}" '{state: $state, labels: ($labels | map({name: .}))}' > "$WORK/issue.json"
}
recent() {  # recent <n> [request]: n triage comments by the App in the last hours
  local marker=""
  [ "${2:-}" = request ] && marker='\n<!-- bot-triage-request -->'
  jq -n --argjson n "$1" --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg m "$marker" \
    '[range($n) | {user: {login: "my-app[bot]"}, created_at: $at, body: ("<!-- bot-triage: bug -->" + $m)}]' > "$WORK/recent.json"
}
DEFAULT_TARGETS='{"me/pkg": {"datashield": true}, "me/other": {"daily-limit": 1}}'
run() {  # run [command]; REQ_REPO, REQ_ISSUE, REQ, AT, LIMIT, TARGETS_JSON, FAIL override
  local targets="${TARGETS_JSON:-$DEFAULT_TARGETS}"
  (cd "$WORK" && PATH="$BIN:$PATH" COMMAND="${1:-run}" GH_TOKEN=x GITHUB_OUTPUT="$WORK/out.txt" \
    TARGETS="$targets" \
    REQUEST_REPOSITORY="${REQ_REPO-me/pkg}" REQUEST_ISSUE="${REQ_ISSUE-7}" REQUEST="${REQ:-false}" REQUESTED_AT="${AT:-}" \
    DAILY_LIMIT="${LIMIT:-20}" MAX_PER_RUN="${MAX:-10}" ALLOWED_LOGINS=FlorianSchw APP_LOGIN="my-app[bot]" \
    TRIAGE_COMMAND="${FAIL:+exit 1; }"'echo "$TRIAGE_REPOSITORY#$ISSUE_NUMBER request=$TRIAGE_REQUEST ds=$TRIAGE_DATASHIELD" >> "'"$WORK"'/triaged.txt"' \
    bash "$SCRIPT" > "$WORK/log.txt" 2>&1)
}
triaged() { grep -qx "$1" "$WORK/triaged.txt"; }
nothing() { [ ! -s "$WORK/triaged.txt" ]; }
called() { grep -qx "$1" "$WORK/calls.txt"; }

reset; run; triaged "me/pkg#7 request=false ds=true"; check "a started issue is triaged with its target's settings" $?
reset; REQ_REPO=you/elsewhere run; nothing; check "a repository not in targets: no triage" $?
reset; REQ_ISSUE='7; rm -rf /' run; nothing; check "a non-numeric issue: refused" $?
reset; issue closed; run; nothing; check "a closed issue: no triage" $?
reset; issue open '["bot-proceed"]'; run; nothing; check "an approved issue: no triage" $?

reset; recent 20; run; nothing && called "add bot-triage-waiting"; check "at the daily limit: held back with the waiting label" $?
reset; recent 20 request; run; triaged "me/pkg#7 request=false ds=true"; check "requested triages don't count towards the limit" $?
reset; recent 19; run; triaged "me/pkg#7 request=false ds=true"; check "below the limit: triaged" $?
reset; recent 1; REQ_REPO=me/other run; nothing; check "a target's own daily-limit wins" $?
reset; recent 50; LIMIT=0 run; triaged "me/pkg#7 request=false ds=true"; check "limit 0: no limit" $?

reset; echo '[{"user": {"login": "my-app[bot]"}, "created_at": "2026-12-01T10:05:00Z", "body": "<!-- bot-triage: bug -->"}]' > "$WORK/comments.json"
AT=2026-12-01T10:00:00Z run; nothing; check "triaged since it was handed over: nothing to do" $?
AT=2026-12-01T10:10:00Z run; triaged "me/pkg#7 request=false ds=true"; check "an older triage doesn't stop a new one" $?

reset; issue open '["bot-triage"]'; echo '[{"event": "labeled", "label": {"name": "bot-triage"}, "actor": {"login": "FlorianSchw"}}]' > "$WORK/events.json"
recent 20; REQ=true run; triaged "me/pkg#7 request=true ds=true" && called "remove bot-triage"; check "a listed login's request: triaged past the limit, label removed" $?
reset; issue open '["bot-triage"]'; echo '[{"event": "labeled", "label": {"name": "bot-triage"}, "actor": {"login": "stranger"}}]' > "$WORK/events.json"
REQ=true run; nothing && called "remove bot-triage"; check "a request by someone not listed: refused, label removed" $?
reset; echo '[{"event": "labeled", "label": {"name": "bot-triage"}, "actor": {"login": "FlorianSchw"}}]' > "$WORK/events.json"
REQ=true run; nothing; check "a request whose label is gone: refused" $?

reset; echo '[{"number": 3}, {"number": 7}, {"number": 9, "pull_request": {}}]' > "$WORK/waiting.json"
issue open '["bot-triage-waiting"]'; REQ_REPO="" REQ_ISSUE="" TARGETS_JSON='{"me/pkg": {}}' run
triaged "me/pkg#3 request=false ds=" && triaged "me/pkg#7 request=false ds=" && [ "$(wc -l < "$WORK/triaged.txt")" = 2 ] && called "remove bot-triage-waiting"
check "a scheduled run triages the waiting issues and removes the label" $?
reset; echo '[{"number": 7}]' > "$WORK/waiting.json"; issue open '["bot-triage-waiting"]'; TARGETS_JSON='{"me/pkg": {}}' run
[ "$(wc -l < "$WORK/triaged.txt")" = 1 ]; check "an issue both started and waiting is triaged once" $?
reset; echo '[{"number": 3}, {"number": 4}]' > "$WORK/waiting.json"; MAX=1 REQ_REPO="" REQ_ISSUE="" TARGETS_JSON='{"me/pkg": {}}' run
[ "$(wc -l < "$WORK/triaged.txt")" = 1 ] && called "add bot-triage-waiting"; check "past max-per-run: the rest waits" $?
reset; echo '[{"number": 3}]' > "$WORK/waiting.json"; issue closed '["bot-triage-waiting"]'; REQ_REPO="" REQ_ISSUE="" TARGETS_JSON='{"me/pkg": {}}' run
nothing && called "remove bot-triage-waiting"; check "a waiting issue closed meanwhile: label removed, no triage" $?

reset; FAIL=1 run; rc=$?; [ "$rc" -ne 0 ] && called "add bot-triage-waiting"; check "a failed triage fails the run and waits for a retry" $?
reset; issue open '["bot-triage-waiting"]'; FAIL=1 run; called "remove bot-triage-waiting" && ! called "add bot-triage-waiting"; check "a second failure: label removed, no more retries" $?
reset; echo '[{"number": 3}, {"number": 4}]' > "$WORK/waiting.json"; FAIL=1 REQ_REPO="" REQ_ISSUE="" TARGETS_JSON='{"me/pkg": {}}' run
[ "$(grep -c '^add bot-triage-waiting' "$WORK/calls.txt")" = 2 ] && [ ! -s "$WORK/triaged.txt" ] && grep -q "left for a later run (a triage before it failed)" "$WORK/log.txt"
check "after a failure the run stops; the rest keeps waiting" $?

reset; echo '[{"number": 3}]' > "$WORK/waiting.json"; TARGETS_JSON='{"me/pkg": {}}' run list; grep -qx 'count=2' "$WORK/out.txt"; check "list counts the started and the waiting issues" $?
reset; REQ_REPO="" REQ_ISSUE="" run list; grep -qx 'count=0' "$WORK/out.txt"; check "list: nothing to do" $?

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
