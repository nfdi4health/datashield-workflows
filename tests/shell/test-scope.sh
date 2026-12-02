#!/usr/bin/env bash
# Tests for the scope and change-detection scripts of
# .github/actions/resolve-suggestion-scope/, in throwaway git repositories,
# with a stand-in for `gh` (and for `jq` where it isn't installed, `yq` where it isn't mikefarah's).
#   bash tests/shell/test-scope.sh
# Prints one line per test and exits non-zero if any failed.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCOPE="$ROOT/.github/actions/resolve-suggestion-scope"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
BIN="$WORK/bin"
mkdir -p "$BIN"
command -v jq > /dev/null || printf '#!/usr/bin/env bash\n' > "$BIN/jq"   # event fields: none
# yq: mikefarah's (as on GitHub's runners); another one, such as the Python
# yq of some distributions, takes other arguments, so it gets the stand-in too.
yq --version 2> /dev/null | grep -q mikefarah || printf '#!/usr/bin/env bash\n' > "$BIN/yq"   # bot-authors lists: none
chmod +x "$BIN"/* 2> /dev/null || true
echo '{}' > "$WORK/event.json"
echo '{}' > "$WORK/bot.yml"

passed=0
failed=0
check() {  # check <name> <condition result>
  if [ "$2" = 0 ]; then echo "ok   $1"; passed=$((passed + 1)); else echo "FAIL $1"; failed=$((failed + 1)); fi
}
g() { git -c user.email=t@t -c user.name=dev "$@"; }

# --- resolve-suggestion-scope.sh --------------------------------------------------

scope() {  # scope <event> <ref_name> <review_scope> <allow_scheduled> <review_branch> [head_ref]
  : > "$WORK/out.txt"
  PATH="$BIN:$PATH" GITHUB_EVENT_NAME="$1" GITHUB_EVENT_PATH="$WORK/event.json" GITHUB_OUTPUT="$WORK/out.txt" \
    GITHUB_REF="refs/heads/$2" REF_NAME="$2" HEAD_REF="${6:-}" ACTOR="${ACTOR:-someone}" SELF_TEST="${SELF_TEST:-false}" \
    REVIEW_SCOPE="$3" ALLOW_SCHEDULED="$4" REVIEW_BRANCH="$5" GITHUB_REPOSITORY=me/pkg \
    bash "$SCOPE/resolve-suggestion-scope.sh" > /dev/null 2>&1
  cat "$WORK/out.txt"
}
out="$(scope schedule main changed true "")";            grep -qx "mode=changed" <<< "$out" && grep -qx "branch=dev" <<< "$out"; check "schedule: changed on dev" $?
out="$(scope workflow_dispatch feature changed true "")"; grep -qx "branch=feature" <<< "$out"; check "manual run: the chosen branch" $?
out="$(scope workflow_dispatch main all true "")";     grep -qx "mode=all" <<< "$out"; check "review-scope all: full review" $?
out="$(scope schedule main changed false "")";            grep -qx "skip=true" <<< "$out"; check "authors: no scheduled runs" $?
out="$(scope pull_request x changed true "" bot-suggest/tests/dev)"; grep -qx "skip=true" <<< "$out"; check "bot branch skipped" $?
out="$(scope pull_request x changed true "" agent-suggest/fix/issue-12)"; grep -qx "skip=false" <<< "$out"; check "implementer branch reviewed (its own commits are left out by author)" $?
out="$(scope pull_request x changed true "" agent-suggest/feat/oracle)"; grep -qx "skip=false" <<< "$out"; check "session branch reviewed" $?
out="$(ACTOR='dependabot[bot]' scope pull_request x changed true "" dependabot/x)"; grep -qx "skip=true" <<< "$out"; check "Dependabot skipped (no secrets)" $?
out="$(ACTOR='dependabot[bot]' SELF_TEST=true scope pull_request x changed true "" dependabot/x)"; grep -qx "skip=false" <<< "$out"; check "Dependabot not skipped in a self-test" $?
echo '{"pull_request": {"draft": true}}' > "$WORK/event.json"
out="$(scope pull_request x changed true "" agent-suggest/fix/issue-7)"; grep -qx "skip=true" <<< "$out"; check "draft pull request skipped" $?
echo '{"pull_request": {"draft": false}}' > "$WORK/event.json"
out="$(scope pull_request x changed true "" agent-suggest/fix/typo)"; grep -qx "skip=false" <<< "$out"; check "ready pull request of a session branch reviewed" $?
out="$(scope pull_request x changed true "" agent-suggest/fix/issue-7)"; grep -qx "skip=false" <<< "$out"; check "ready pull request of the implementer reviewed" $?
echo '{}' > "$WORK/event.json"

# --- determine-changes.sh with review-history.sh ------------------------------------

repo="$WORK/repo"
mkdir -p "$repo/R" && cd "$repo" || exit 1
git init -q -b dev .
echo a > R/a.R; echo b > R/b.R; g add -A; g commit -qm c1
echo a2 > R/a.R; g commit -qam c2; c2=$(git rev-parse HEAD)
git checkout -qb feature; echo c > R/c.R; g add -A; g commit -qm c3; c3=$(git rev-parse HEAD)
git checkout -q dev; g merge -q --no-ff feature -m "Merge feature"; git branch -qD feature
echo d > R/d.R; g add -A; g commit -qm c4

# gh: an earlier review of dev at c2 (b.R failed there), then a reviewed PR (c.R).
cat > "$BIN/gh" <<EOF
#!/usr/bin/env bash
case "\$*" in
  "pr list"*) ;;
  *"/actions/workflows/"*) printf '200\tpull_request\t$c2\n100\tschedule\t\n' ;;
  *"/runs/200/jobs"*) echo 2001 ;;
  *"/runs/100/jobs"*) echo 1001 ;;
  *"/check-runs/2001/annotations"*) printf 'bot-suggest review\t.github\ttests feature $c3\n' ;;
  *"/check-runs/1001/annotations"*) printf 'bot-suggest review\t.github\ttests dev $c2\nSuggestion not made\tR/b.R\tClaude call failed\n' ;;
esac
EOF
chmod +x "$BIN/gh"

changes() {  # changes <event> <workflow ref>
  : > "$WORK/out.txt"
  PATH="$BIN:$PATH" GITHUB_EVENT_NAME="$1" GITHUB_EVENT_PATH="$WORK/event.json" GITHUB_OUTPUT="$WORK/out.txt" \
    GITHUB_REPOSITORY=me/pkg GITHUB_WORKFLOW_REF="me/pkg/.github/workflows/test-suggest.yml@$2" GITHUB_RUN_ID=300 \
    BRANCH=dev SUB_BRANCH=bot-suggest/tests/dev FILE_PATTERN='R/*.R' BOT_CONFIG="$WORK/bot.yml" \
    bash "$SCOPE/determine-changes.sh" > /dev/null 2>&1
}
changes workflow_dispatch refs/heads/dev
rc=1; if [ "$(paste -sd, files_to_check.txt)" = "R/b.R,R/d.R" ]; then rc=0; fi
check "manual run: changes since the last review, its failed file, not the PR's" "$rc"
grep -qx "count=2" "$WORK/out.txt"; check "manual run: count" $?
rc=1; if [ ! -e history_failed.txt ] && [ ! -e history_pr.txt ]; then rc=0; fi
check "no temporary files left" "$rc"

printf '#!/usr/bin/env bash\n' > "$BIN/gh"   # no earlier runs
changes schedule refs/heads/main
[ ! -s files_to_check.txt ] && grep -qx "count=0" "$WORK/out.txt"; check "first scheduled run: nothing, becomes the starting point" $?

# The implementer's commits are left out by author (bot_names), a person's
# commit on its branch is reviewed. yq: a stand-in listing the bot name.
printf '#!/usr/bin/env bash\ncase "$*" in *bot_names*) echo datashield-implementer ;; esac\n' > "$BIN/yq"; chmod +x "$BIN/yq"
c4=$(git rev-parse HEAD)
cat > "$BIN/gh" <<EOF
#!/usr/bin/env bash
case "\$*" in
  "pr list"*) ;;
  *"/actions/workflows/"*) printf '100\tschedule\t\n' ;;
  *"/runs/100/jobs"*) echo 1001 ;;
  *"/check-runs/1001/annotations"*) printf 'bot-suggest review\t.github\ttests dev $c4\n' ;;
esac
EOF
git checkout -q -b agent-suggest/fix/issue-9
echo e > R/e.R; git add -A; git -c user.email=i@i -c user.name=datashield-implementer commit -qm "fix: by the implementer"
echo f > R/f.R; g add -A; g commit -qm "fix: by a person"
changes workflow_dispatch refs/heads/agent-suggest/fix/issue-9
rc=1; if grep -qx "R/f.R" files_to_check.txt && ! grep -qx "R/e.R" files_to_check.txt; then rc=0; fi
check "implementer's commit left out, a person's reviewed" "$rc"

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
