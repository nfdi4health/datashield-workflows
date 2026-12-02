#!/usr/bin/env bash
# shellcheck disable=SC2319  # `[ ... ]; check ... $?` is the style of these tests
# Tests for .github/actions/subscription-gate/, with a stand-in for `gh`.
#   bash tests/shell/test-subscription-gate.sh
# Prints one line per test and exits non-zero if any failed.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/.github/actions/subscription-gate/subscription-gate.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
BIN="$WORK/bin"
mkdir -p "$BIN"

passed=0
failed=0
check() {  # check <name> <condition result>
  if [ "$2" = 0 ]; then echo "ok   $1"; passed=$((passed + 1)); else echo "FAIL $1"; failed=$((failed + 1)); fi
}

# gh: the owner type from $WORK/type (empty: the read fails), the direct
# admins from $WORK/admins (missing file: the read fails).
cat > "$BIN/gh" <<STANDIN
#!/usr/bin/env bash
case "\$*" in
  *collaborators*) [ -f "$WORK/admins" ] || exit 1; cat "$WORK/admins" ;;
  *) [ -s "$WORK/type" ] || exit 1; cat "$WORK/type" ;;
esac
STANDIN
chmod +x "$BIN/gh"

gate() {  # gate <actor> [repository]; LOGINS, LAST_TRY, TOKEN from the environment
  : > "$WORK/out.txt"
  PATH="$BIN:$PATH" GITHUB_OUTPUT="$WORK/out.txt" ACTOR="$1" GITHUB_REPOSITORY="${2:-me/pkg}" \
    LOGINS="${LOGINS:-}" LAST_TRY="${LAST_TRY:-true}" GH_TOKEN="${TOKEN-t}" bash "$SCRIPT" > "$WORK/log.txt" 2>&1
}
ok() { grep -qx "ok=$1" "$WORK/out.txt"; }

echo User > "$WORK/type"
gate me;            ok true;  check "personal repository: the owner" $?
gate someone;       ok false; check "personal repository: anyone else" $?
LOGINS="a, someone" gate someone; ok true; check "listed login" $?
LOGINS="a b" gate me; ok false; check "listed logins replace the owner" $?

echo Organization > "$WORK/type"
printf 'creator\nother-admin\n' > "$WORK/admins"
gate creator org/pkg;      ok true;  check "organization: a direct admin" $?
gate org org/pkg;          ok false; check "organization: the organization's name is no person" $?
gate org-owner org/pkg;    ok false; check "organization: an owner who is no direct admin" $?
rm "$WORK/admins"
gate creator org/pkg;      ok false; check "organization: unreadable admins mean not allowed" $?
grep -q "subscription-logins" "$WORK/log.txt"; check "... with a hint to subscription-logins" $?
LAST_TRY=false gate creator org/pkg; ok retry; check "organization: unreadable admins, another token to try" $?

: > "$WORK/type"
gate me;                   ok false; check "unreadable repository: not allowed" $?
LAST_TRY=false gate me;    ok retry; check "unreadable repository, another token to try" $?
TOKEN="" gate me;          ok false; check "no token: not allowed" $?

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
