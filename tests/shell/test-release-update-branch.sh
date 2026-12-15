#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2319  # backticks in single quotes are meant
# literally; `[ ... ]; check ... $?` is the style of this file
# Tests for .github/actions/release-update-branch/, with a stand-in for `gh`
# that answers from files and records every call. Needs jq.
#   bash tests/shell/test-release-update-branch.sh
# Prints one line per test and exits non-zero if any failed.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ACTION="$ROOT/.github/actions/release-update-branch"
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

SHA=abc1234def5678900000000000000000000000ff

# gh: answers from $WORK (compare.json; open-pr holds the number of an open
# pull request; a non-empty *-error file makes that call fail with its text)
# and writes each call to $WORK/calls, one argument per field.
cat > "$BIN/gh" <<STANDIN
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/calls"
fail_with() { [ ! -s "\$1" ] || { cat "\$1" >&2; exit 1; }; }
case "\$*" in
  "api repos/me/pkg/compare/"*) fail_with "$WORK/compare-error"; cat "$WORK/compare.json" ;;
  "api repos/me/pkg/git/ref/heads/"*) echo "$SHA" ;;
  "api -X PATCH repos/me/pkg/git/refs/heads/"*) fail_with "$WORK/patch-error" ;;
  "api repos/me/pkg/pulls?state=open"*) cat "$WORK/open-pr" ;;
  "api -X POST repos/me/pkg/git/refs"*) fail_with "$WORK/ref-error" ;;
  "api -X POST repos/me/pkg/pulls"*) fail_with "$WORK/pr-error"; echo 31 ;;
esac
STANDIN
chmod +x "$BIN/gh"

# state <status> [ahead] [behind]: how the release branch stands to dev.
state() {
  : > "$WORK/calls"; : > "$WORK/open-pr"; : > "$WORK/summary"
  : > "$WORK/compare-error"; : > "$WORK/patch-error"; : > "$WORK/ref-error"; : > "$WORK/pr-error"
  jq -n --arg status "$1" --argjson ahead "${2:-0}" --argjson behind "${3:-0}" \
    '{status: $status, ahead_by: $ahead, behind_by: $behind}' > "$WORK/compare.json"
}
# run [branch] [release branch]
run() {
  (cd "$WORK" && PATH="$BIN:$PATH" GITHUB_REPOSITORY=me/pkg GITHUB_STEP_SUMMARY="$WORK/summary" \
    BRANCH="${1:-dev}" RELEASE_BRANCH="${2:-main}" \
    bash "$ACTION/release-update-branch.sh" > "$WORK/out.txt" 2>&1)
}
called() { grep -qF -- "$1" "$WORK/calls"; }
writes() { grep -cE 'api -X (POST|PATCH|DELETE|PUT)' "$WORK/calls"; }
said() { grep -qF -- "$1" "$WORK/out.txt"; }

# --- nothing to do -----------------------------------------------------------

state identical; run; status=$?
[ "$status" = 0 ] && [ "$(writes)" = 0 ]; check "identical branches: nothing is written" $?
called "api repos/me/pkg/compare/dev...main"; check "the release branch is compared with the development branch" $?

state behind 0 3; run; status=$?
[ "$status" = 0 ] && [ "$(writes)" = 0 ] && said "nothing to do"; check "dev holds everything of main and more: nothing is written" $?

# --- fast-forward ------------------------------------------------------------

state ahead 2 0; run; status=$?
[ "$status" = 0 ] && called "api -X PATCH repos/me/pkg/git/refs/heads/dev -f sha=$SHA -F force=false"
check "main ahead: dev is moved to main's commit, never forced" $?
[ "$(writes)" = 1 ] && ! called "repos/me/pkg/pulls"; check "main ahead: no branch and no pull request" $?
! said "::warning::" && grep -qF 'moved forward to `main`' "$WORK/summary"; check "main ahead: reported in the summary, without a warning" $?

state ahead 2 0; run develop release
called "api repos/me/pkg/compare/develop...release" && called "api -X PATCH repos/me/pkg/git/refs/heads/develop -f sha=$SHA"
check "other branch names are used" $?

# --- pull request ------------------------------------------------------------

state diverged 2 1; run; status=$?
[ "$status" = 0 ] && ! called "api -X PATCH"; check "diverged: no fast-forward is tried" $?
called "api -X POST repos/me/pkg/git/refs -f ref=refs/heads/bot-suggest/update-dev/abc1234 -f sha=$SHA"
check "diverged: a branch at main's commit" $?
called "api -X POST repos/me/pkg/pulls -f title=chore: bring dev up to date with main -f head=bot-suggest/update-dev/abc1234 -f base=dev"
check "diverged: a pull request from that branch into dev" $?
called 'Merge this pull request with a merge commit' && called '`dev` has 1 commit(s) that `main` doesn'"'"'t have'
check "diverged: the description says why and how to merge" $?
! grep -iE '\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?[[:space:]]+#[0-9]+' "$WORK/calls" > /dev/null && ! grep -q '@' "$WORK/calls"
check "diverged: no closing keyword and no mention in the description" $?
said "::warning::" && said "Pull request #31"; check "diverged: a warning names the pull request" $?
! called "refs/heads/main"; check "diverged: the release branch is not written to" $?

state ahead 2 0; echo "HTTP 422: Repository rule violations found" > "$WORK/patch-error"; run; status=$?
[ "$status" = 0 ] && called "api -X PATCH repos/me/pkg/git/refs/heads/dev" && called "api -X POST repos/me/pkg/pulls"
check "refused fast-forward: a pull request instead" $?
called 'the direct update of `dev` was refused'; check "refused fast-forward: the description says so" $?
said "Repository rule violations found"; check "refused fast-forward: GitHub's answer is in the log" $?

state diverged 2 1; echo 27 > "$WORK/open-pr"; run; status=$?
[ "$status" = 0 ] && [ "$(writes)" = 0 ] && said "#27 already brings"; check "an open pull request for this commit: nothing more" $?
called "api repos/me/pkg/pulls?state=open&base=dev&head=me:bot-suggest/update-dev/abc1234"
check "the open pull request is looked up by its branch" $?

state diverged 2 1; echo "HTTP 422: Reference already exists" > "$WORK/ref-error"; run; status=$?
[ "$status" = 0 ] && called "api -X POST repos/me/pkg/pulls"; check "the branch is left from an earlier run: the pull request is still opened" $?

# --- failures ----------------------------------------------------------------

state diverged 2 1; echo "HTTP 403: Resource not accessible by integration" > "$WORK/ref-error"; run; status=$?
[ "$status" != 0 ] && said "::error::" && ! called "api -X POST repos/me/pkg/pulls"; check "the branch can't be created: the job fails" $?

state diverged 2 1; echo "HTTP 403: GitHub Actions is not permitted to create pull requests" > "$WORK/pr-error"; run; status=$?
[ "$status" != 0 ] && said "::error::"; check "the pull request can't be opened: the job fails" $?

state identical; echo "HTTP 404: Not Found" > "$WORK/compare-error"; run; status=$?
[ "$status" != 0 ] && said "do both branches exist?" && [ "$(writes)" = 0 ]; check "a branch is missing: the job fails, nothing written" $?

state identical; run dev dev; status=$?
[ "$status" != 0 ] && [ ! -s "$WORK/calls" ]; check "the same branch twice: refused before any call" $?

echo
echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
