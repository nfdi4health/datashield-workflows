#!/usr/bin/env bash
# shellcheck disable=SC2319  # `[ ... ]; check ... $?` is the style of this file
# Tests for the implementer's scripts between the agents (run-oracle.sh,
# run-checks.sh, run-docs.sh in .github/actions/implementer) in a pair run:
# a client package with its server package in .agent/server, each a git
# repository. Real git, no R (SETUP=none: the checks themselves are R CMD
# check, which isn't what is tested here). Needs jq.
#   bash tests/shell/test-implementer-pair.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ACTION="$ROOT/.github/actions/implementer"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

passed=0
failed=0
check() { if [ "$2" = 0 ]; then echo "ok   $1"; passed=$((passed + 1)); else echo "FAIL $1"; failed=$((failed + 1)); fi; }

# A package repository with one commit, which is also origin/dev.
new_repo() {
  mkdir -p "$1/R" "$1/tests/testthat"
  git -C "$1" init -q -b dev
  git -C "$1" config user.email t@t
  git -C "$1" config user.name t
  echo "f <- function() 1" > "$1/R/f.R"
  echo "Package: p" > "$1/DESCRIPTION"
  git -C "$1" add .
  git -C "$1" commit -q -m base
  git -C "$1" update-ref refs/remotes/origin/dev HEAD
  echo ".agent/" >> "$1/.git/info/exclude"
  git -C "$1" switch -q --create work
}
# commit <repository> <file> <content> <message>
commit() {
  mkdir -p "$(dirname "$1/$2")"
  echo "$3" > "$1/$2"
  git -C "$1" add "$2"
  git -C "$1" commit -q -m "$4"
}
# A fresh client in $WORK/<name> with its server package in .agent/server.
new_pair() {
  CLIENT="$WORK/$1"
  SERVER_DIR="$CLIENT/.agent/server"
  new_repo "$CLIENT"
  new_repo "$SERVER_DIR"
}
# run <script> [arguments]: in the client, as the workflow's step does.
run() {
  local script="$1"
  shift
  (cd "$CLIENT" && PAIR="${PAIR:-true}" SETUP=none BASE=dev SERVER_BRANCH=dev SERVER=org/pkgServer bash "$ACTION/$script" "$@") > "$WORK/out.txt" 2>&1
}

# --- tests from the spec -------------------------------------------------------

new_pair oracle
commit "$CLIENT" tests/testthat/test-f.R "test client" "test: client"
commit "$SERVER_DIR" tests/testthat/test-fDS.R "test server" "test: server"
echo "Where the values come from." > "$CLIENT/.agent/oracle-notes.md"
run run-oracle.sh
[ "$(jq -r '.files[0]' "$CLIENT/.agent/oracle.json")" = tests/testthat/test-f.R ]; check "oracle: the client's tests are recorded" $?
[ "$(jq -r '.files[0]' "$SERVER_DIR/.agent/oracle.json")" = tests/testthat/test-fDS.R ]; check "oracle: the server package's tests are recorded in its own folder" $?
[ "$(jq -r .sha "$SERVER_DIR/.agent/oracle.json")" = "$(git -C "$SERVER_DIR" rev-parse HEAD)" ]; check "oracle: with the server package's own commit" $?
grep -q "Where the values come from" "$SERVER_DIR/.agent/oracle.md"; check "oracle: the notes reach the server package's report too" $?

new_pair oracle-outside
commit "$CLIENT" tests/testthat/test-f.R "test client" "test: client"
commit "$SERVER_DIR" R/fDS.R "fDS <- function() 2" "feat: not a test"
run run-oracle.sh
[ "$(git -C "$SERVER_DIR" rev-parse HEAD)" = "$(git -C "$SERVER_DIR" rev-parse origin/dev)" ]; check "oracle: server work outside tests/ is thrown away" $?
[ ! -f "$SERVER_DIR/.agent/oracle.json" ] && [ -f "$CLIENT/.agent/oracle.json" ]; check "oracle: the client's tests are kept all the same" $?

new_pair oracle-single
commit "$SERVER_DIR" tests/testthat/test-fDS.R "test server" "test: server"
PAIR=false run run-oracle.sh
[ ! -d "$SERVER_DIR/.agent" ]; check "oracle: without a pair run the server package is left alone" $?

# --- the checks ----------------------------------------------------------------

new_pair checks
commit "$SERVER_DIR" tests/testthat/test-fDS.R "test server" "test: server"
run run-oracle.sh
run run-checks.sh
[ "$(jq -r .ok "$CLIENT/.agent/checks.json")" = true ] && [ "$(jq -r .server.ok "$CLIENT/.agent/checks.json")" = true ]; check "checks: both packages checked, one result" $?
grep -q "### Server package (org/pkgServer)" "$CLIENT/.agent/checks.md" && grep -q "### This package, with the changed server package installed" "$CLIENT/.agent/checks.md"
check "checks: the report has a part per package" $?
grep -q "###" "$SERVER_DIR/.agent/checks.md"; [ $? = 1 ]; check "checks: the server package's own report has only its part" $?

# The writer changes a test written from the spec, in the server package.
commit "$SERVER_DIR" tests/testthat/test-fDS.R "bent" "test: bend it"
run run-checks.sh
[ "$(jq -r .ok "$CLIENT/.agent/checks.json")" = false ] && [ "$(jq -r .server.oracle_changed "$CLIENT/.agent/checks.json")" = true ]; check "checks: a changed spec test in the server package fails the whole" $?
grep -q "tests written from the spec were changed" "$CLIENT/.agent/checks.md"; check "checks: and the report says so" $?

new_pair checks-single
PAIR=false run run-checks.sh
[ "$(jq -r .ok "$CLIENT/.agent/checks.json")" = true ] && [ "$(jq -r 'has("server")' "$CLIENT/.agent/checks.json")" = false ] && [ ! -d "$SERVER_DIR/.agent" ]
check "checks: without a pair run only this package" $?

# --- the documentation step ----------------------------------------------------

docs() { # docs scope|verdict [AGENT_OUTCOME]
  (cd "$CLIENT" && PAIR="${PAIR:-true}" START="$START" SERVER_START="$SERVER_START" AGENT_OUTCOME="${2:-success}" GITHUB_OUTPUT="$WORK/github-output" \
    bash "$ACTION/run-docs.sh" "$1") > "$WORK/out.txt" 2>&1
}
changed() { tail -n 1 "$WORK/github-output"; }
start_docs() {
  new_pair "$1"
  : > "$WORK/github-output"
  mkdir -p "$CLIENT/.agent" "$SERVER_DIR/.agent"
  echo '{"ok": true}' > "$CLIENT/.agent/checks.json"
  echo '{"ok": true}' > "$SERVER_DIR/.agent/checks.json"
  START="$(git -C "$CLIENT" rev-parse HEAD)"
  SERVER_START="$(git -C "$SERVER_DIR" rev-parse HEAD)"
}

start_docs docs-server-only
commit "$SERVER_DIR" R/f.R "#' Documented
f <- function() 1" "docs: server"
docs scope
[ "$(changed)" = "changed=true" ]; check "docs: documentation changed in the server package alone counts as changed" $?
# shellcheck disable=SC2016 # backticks are Markdown, not a command
grep -q "needed no update" "$CLIENT/.agent/docs.md" && grep -q 'updated: `R/f.R`' "$SERVER_DIR/.agent/docs.md"; check "docs: each package has its own note" $?
[ -f "$CLIENT/.agent/before-docs-checks.json" ] && [ -f "$SERVER_DIR/.agent/before-docs-checks.json" ]; check "docs: the checks before the step are kept for both" $?

# The checks fail afterwards: both packages go back.
echo '{"ok": false}' > "$CLIENT/.agent/checks.json"
docs verdict
[ "$(git -C "$SERVER_DIR" rev-parse HEAD)" = "$SERVER_START" ]; check "docs: checks failing afterwards drop the server package's commits" $?
[ "$(jq -r .ok "$CLIENT/.agent/checks.json")" = true ]; check "docs: and restore the earlier checks" $?
grep -q "made the checks fail" "$SERVER_DIR/.agent/docs.md"; check "docs: the server package's note says why" $?

start_docs docs-code
commit "$CLIENT" R/f.R "#' Documented
f <- function() 1" "docs: client"
commit "$SERVER_DIR" R/f.R "f <- function() 2" "docs: not documentation"
docs scope
[ "$(git -C "$SERVER_DIR" rev-parse HEAD)" = "$SERVER_START" ] && [ "$(git -C "$CLIENT" rev-parse HEAD)" != "$START" ]; check "docs: code changed in the server package is dropped there, the client's documentation kept" $?
[ "$(changed)" = "changed=true" ]; check "docs: still changed, for the client" $?

start_docs docs-unfinished
commit "$CLIENT" R/f.R "#' Documented
f <- function() 1" "docs: client"
commit "$SERVER_DIR" R/f.R "#' Documented
f <- function() 1" "docs: server"
docs scope failure
[ "$(changed)" = "changed=false" ] && [ "$(git -C "$CLIENT" rev-parse HEAD)" = "$START" ] && [ "$(git -C "$SERVER_DIR" rev-parse HEAD)" = "$SERVER_START" ]
check "docs: a step that didn't finish is dropped in both packages" $?

start_docs docs-single
commit "$CLIENT" R/f.R "#' Documented
f <- function() 1" "docs: client"
commit "$SERVER_DIR" R/f.R "f <- function() 2" "feat: someone else's"
PAIR=false docs scope
[ "$(changed)" = "changed=true" ] && [ "$(git -C "$SERVER_DIR" rev-parse HEAD)" != "$SERVER_START" ] && [ ! -f "$SERVER_DIR/.agent/docs.md" ]
check "docs: without a pair run the server package is left alone" $?

echo ""
echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
