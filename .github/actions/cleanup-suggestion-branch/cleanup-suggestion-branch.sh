#!/usr/bin/env bash
# Deletes the branches a closed bot or agent pull request leaves behind.
# Called by action.yml. Reads GH_TOKEN, GITHUB_REPOSITORY, BRANCH (the
# closed pull request's head) and BASE (its base).
#   1. BRANCH, unless an open pull request still uses it — as its head, or
#      as its base: a bot PR into it would lose its base (GitHub starts no
#      workflow for it any more, so it gets no outcome record and its own
#      branch stays; seen 2026-12-02).
#   2. BASE, once the last such bot PR is closed: only a bot-suggest/* or
#      agent-suggest/* branch, only if its own pull request is closed and no
#      open pull request uses it.
set -eo pipefail

repo="$GITHUB_REPOSITORY"
: "${BRANCH:?}" "${BASE:?}"

# Open pull requests with $1 as head or base.
open_users() {
  local head base
  head="$(gh pr list --repo "$repo" --head "$1" --state open --json number --jq 'length')"
  base="$(gh pr list --repo "$repo" --base "$1" --state open --json number --jq 'length')"
  echo $((head + base))
}

delete_branch() {
  if gh api -X DELETE "repos/$repo/git/refs/heads/$1" > /dev/null; then
    echo "Deleted $1."
  else
    echo "$1 is already gone."
  fi
}

if [ "$(open_users "$BRANCH")" != "0" ]; then
  echo "An open pull request still uses $BRANCH (as its head or base) — leaving it."
else
  delete_branch "$BRANCH"
fi

case "$BASE" in
  bot-suggest/*|agent-suggest/*) ;;
  *) exit 0 ;;
esac
[ "$(open_users "$BASE")" = "0" ] || { echo "$BASE is still in use — leaving it."; exit 0; }
own_closed="$(gh pr list --repo "$repo" --head "$BASE" --state all --json state --jq '[.[] | select(.state != "OPEN")] | length')"
if [ "$own_closed" != "0" ]; then
  echo "$BASE: its own pull request is closed and nothing uses it any more."
  delete_branch "$BASE"
fi
