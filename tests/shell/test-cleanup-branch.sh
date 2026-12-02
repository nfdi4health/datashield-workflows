#!/usr/bin/env bash
# shellcheck disable=SC2319  # `[ ... ]; check ... $?` is the style of this file
# Tests for .github/actions/cleanup-suggestion-branch/, with a stand-in for
# `gh` that answers from files and records every call. Needs jq.
#   bash tests/shell/test-cleanup-branch.sh
# Prints one line per test and exits non-zero if any failed.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/.github/actions/cleanup-suggestion-branch/cleanup-suggestion-branch.sh"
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

# gh: `pr list` answers from $WORK/prs.json (all pull requests: head, base,
# state), filtered by --head / --base / --state and then the --jq filter;
# `api -X DELETE` records the deletion. Every call goes to $WORK/calls.
cat > "$BIN/gh" <<STANDIN
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/calls"
if [ "\$1 \$2" = "pr list" ]; then
  head=""; base=""; state=""; filter=""; prev=""
  for arg in "\$@"; do
    case "\$prev" in --head) head="\$arg" ;; --base) base="\$arg" ;; --state) state="\$arg" ;; --jq) filter="\$arg" ;; esac
    prev="\$arg"
  done
  jq --arg head "\$head" --arg base "\$base" --arg state "\$state" \
    '[.[] | select((\$head == "" or .head == \$head) and (\$base == "" or .base == \$base)
                    and (\$state == "all" or (.state | ascii_downcase) == \$state))]' "$WORK/prs.json" | jq -r "\$filter"
  exit 0
fi
case "\$*" in "api -X DELETE"*) echo "\${4#repos/me/pkg/git/refs/heads/}" >> "$WORK/deleted" ;; esac
STANDIN
chmod +x "$BIN/gh"

# prs <head:base:state> ...: the repository's pull requests.
prs() {
  local spec head base state
  for spec in "$@"; do
    IFS=: read -r head base state <<< "$spec"
    jq -n --arg head "$head" --arg base "$base" --arg state "$state" '{head: $head, base: $base, state: $state}'
  done | jq -s . > "$WORK/prs.json"
}
run() {  # run <branch> <base>
  rm -f "$WORK/calls" "$WORK/deleted"; touch "$WORK/deleted"
  PATH="$BIN:$PATH" GH_TOKEN=x GITHUB_REPOSITORY=me/pkg BRANCH="$1" BASE="$2" bash "$SCRIPT" > "$WORK/out" 2>&1
}
deleted() { paste -sd' ' "$WORK/deleted"; }

# A closed bot PR into dev: its branch goes.
prs "bot-suggest/docs/dev:dev:CLOSED"
run bot-suggest/docs/dev dev
[ "$(deleted)" = "bot-suggest/docs/dev" ]; check "a closed bot PR's branch is deleted" $?

# An agent PR merged while its bot PRs are still open: kept as their base.
prs "agent-suggest/feat/x:dev:MERGED" "bot-suggest/docs/agent-suggest-feat-x:agent-suggest/feat/x:OPEN"
run agent-suggest/feat/x dev
[ -z "$(deleted)" ]; check "a branch that open bot PRs target is kept" $?
grep -q "still uses agent-suggest/feat/x" "$WORK/out"; check "  and the log says why" $?

# The last bot PR into it closes: the bot branch and then the agent branch go.
prs "agent-suggest/feat/x:dev:MERGED" "bot-suggest/docs/agent-suggest-feat-x:agent-suggest/feat/x:CLOSED"
run bot-suggest/docs/agent-suggest-feat-x agent-suggest/feat/x
[ "$(deleted)" = "bot-suggest/docs/agent-suggest-feat-x agent-suggest/feat/x" ]; check "the last bot PR's close also deletes its finished base" $?

# One bot PR closes, the other is still open: the base stays.
prs "agent-suggest/feat/x:dev:CLOSED" "bot-suggest/docs/agent-suggest-feat-x:agent-suggest/feat/x:CLOSED" \
    "bot-suggest/tests/agent-suggest-feat-x:agent-suggest/feat/x:OPEN"
run bot-suggest/docs/agent-suggest-feat-x agent-suggest/feat/x
[ "$(deleted)" = "bot-suggest/docs/agent-suggest-feat-x" ]; check "the base stays while another bot PR targets it" $?

# The base's own PR is still open: it stays.
prs "agent-suggest/feat/x:dev:OPEN" "bot-suggest/docs/agent-suggest-feat-x:agent-suggest/feat/x:MERGED"
run bot-suggest/docs/agent-suggest-feat-x agent-suggest/feat/x
[ "$(deleted)" = "bot-suggest/docs/agent-suggest-feat-x" ]; check "a base whose own PR is open stays" $?

# A person's branch as base is never deleted.
prs "feat/mine:dev:MERGED" "bot-suggest/docs/feat-mine:feat/mine:CLOSED"
run bot-suggest/docs/feat-mine feat/mine
[ "$(deleted)" = "bot-suggest/docs/feat-mine" ]; check "a person's base branch is left alone" $?

# An agent branch that was never a PR's head (no own PR): left alone.
prs "bot-suggest/docs/agent-suggest-feat-y:agent-suggest/feat/y:CLOSED"
run bot-suggest/docs/agent-suggest-feat-y agent-suggest/feat/y
[ "$(deleted)" = "bot-suggest/docs/agent-suggest-feat-y" ]; check "a base without its own closed PR stays" $?

# Another open PR has the same head: kept (as before).
prs "agent-suggest/ci/z:dev:CLOSED" "agent-suggest/ci/z:main:OPEN"
run agent-suggest/ci/z dev
[ -z "$(deleted)" ]; check "a branch another open PR uses as head is kept" $?

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
