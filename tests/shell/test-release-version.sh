#!/usr/bin/env bash
# shellcheck disable=SC2319  # `[ ... ]; check ... $?` is the style of this file
# Tests for .github/actions/shared-files/release-version.sh, with stand-ins
# for git (the tags) and curl (GitHub's compare API). Needs jq.
#   bash tests/shell/test-release-version.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/.github/actions/shared-files/release-version.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
BIN="$WORK/bin"
mkdir -p "$BIN"

passed=0
failed=0
check() { if [ "$2" = 0 ]; then echo "ok   $1"; passed=$((passed + 1)); else echo "FAIL $1"; failed=$((failed + 1)); fi; }

A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
C=cccccccccccccccccccccccccccccccccccccccc
T=dddddddddddddddddddddddddddddddddddddddd
cat > "$BIN/git" <<STANDIN
#!/usr/bin/env bash
cat "$WORK/tags.txt"
STANDIN
# curl: the compare answer for <tag>...<sha> from $WORK/compare-<tag>.json; fails without one.
cat > "$BIN/curl" <<STANDIN
#!/usr/bin/env bash
url="\${*: -1}"
tag="\${url##*/compare/}"; tag="\${tag%%...*}"
[ -f "$WORK/compare-\$tag.json" ] || exit 22
cat "$WORK/compare-\$tag.json"
STANDIN
chmod +x "$BIN/git" "$BIN/curl"

run() { PATH="$BIN:$PATH" bash "$SCRIPT" "$1"; }

printf '%s\trefs/tags/v1\n%s\trefs/tags/v1.0.0\n%s\trefs/tags/v1.1.0\n%s\trefs/tags/v1.1.0^{}\n' "$A" "$A" "$T" "$B" > "$WORK/tags.txt"
[ "$(run "$A")" = v1.0.0 ]; check "a lightweight release tag: its version (the moving v1 ignored)" $?
[ "$(run "$B")" = v1.1.0 ]; check "an annotated tag: the peeled commit counts" $?
[ -z "$(run "$T")" ] || [ "$(run "$T")" != v1.1.0 ]; check "the tag object's own id is not the release commit" $?

echo '{"status": "ahead", "ahead_by": 4}' > "$WORK/compare-v1.1.0.json"
[ "$(run "$C")" = "v1.1.0 + 4 commits" ]; check "a later commit: the newest release + commits ahead" $?
echo '{"status": "ahead", "ahead_by": 1}' > "$WORK/compare-v1.1.0.json"
[ "$(run "$C")" = "v1.1.0 + 1 commit" ]; check "one commit ahead: singular" $?
echo '{"status": "diverged", "ahead_by": 2}' > "$WORK/compare-v1.1.0.json"
echo '{"status": "ahead", "ahead_by": 2}' > "$WORK/compare-v1.0.0.json"
[ "$(run "$C")" = "v1.0.0 + 2 commits" ]; check "a branch from an older release: that release" $?
rm -f "$WORK"/compare-*.json
[ -z "$(run "$C")" ]; check "GitHub can't be asked: nothing, and no failure" $?
: > "$WORK/tags.txt"
[ -z "$(run "$C")" ]; check "no release yet: nothing" $?
[ -z "$(run "not-a-sha")" ]; check "not a commit: nothing" $?

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
