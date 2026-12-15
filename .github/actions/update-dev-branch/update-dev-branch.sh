#!/usr/bin/env bash
# After a release: brings the development branch (BRANCH, usually dev) in
# line with the release branch (RELEASE_BRANCH, usually main). A release
# leaves commits only on the release branch: the merge commit of the release
# pull request and the commit with the new version and NEWS.md. Without
# them the development branch shows the old version, and a later release
# pull request can conflict (in DESCRIPTION the version sits next to the
# authors).
#
#   1. Nothing to do when the development branch already holds every commit
#      of the release branch.
#   2. Fast-forward: when the development branch has no commit the release
#      branch lacks, its pointer is moved to the release branch's commit.
#      No new commit is made, so nothing reaches it that isn't on the
#      release branch. GitHub refuses the move if it is no fast-forward.
#   3. Otherwise (the development branch got new commits during the release,
#      or the move was refused, e.g. by a ruleset the token can't bypass): a
#      pull request into the development branch, from a new branch
#      bot-suggest/update-<BRANCH>/<sha> at the release branch's commit. Its
#      checks run, a person merges it, and conflicts are resolved on that
#      branch; the release branch itself is never changed. Nothing is merged
#      in this script.
#
# Fails only when neither way worked. Needs BRANCH, RELEASE_BRANCH, GH_TOKEN
# and GITHUB_REPOSITORY.
set -euo pipefail

: "${BRANCH:?the branch input is empty}"
: "${RELEASE_BRANCH:?the release-branch input is empty}"
[ "$BRANCH" != "$RELEASE_BRANCH" ] || { echo "::error::branch and release-branch are both '$BRANCH'."; exit 1; }

repo="$GITHUB_REPOSITORY"
owner="${repo%%/*}"
summary() { printf '%s\n' "$1" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

# How the release branch stands to the development branch: ahead (it has
# commits the development branch lacks, and not the other way round),
# diverged (both have commits of their own), identical or behind.
if ! compare="$(gh api "repos/$repo/compare/$BRANCH...$RELEASE_BRANCH?per_page=1")"; then
  echo "::error::Could not compare '$BRANCH' with '$RELEASE_BRANCH' in $repo: do both branches exist?"
  exit 1
fi
status="$(jq -r '.status // ""' <<< "$compare")"
ahead="$(jq -r '.ahead_by // 0' <<< "$compare")"
behind="$(jq -r '.behind_by // 0' <<< "$compare")"

case "$status" in
  identical|behind)
    echo "'$BRANCH' already holds every commit of '$RELEASE_BRANCH': nothing to do."
    summary "\`$BRANCH\` already holds every commit of \`$RELEASE_BRANCH\`."
    exit 0 ;;
  ahead|diverged) ;;
  *) echo "::error::Unexpected answer when comparing '$BRANCH' with '$RELEASE_BRANCH' (status '$status')."; exit 1 ;;
esac

sha="$(gh api "repos/$repo/git/ref/heads/$RELEASE_BRANCH" --jq '.object.sha')" || sha=""
[ -n "$sha" ] || { echo "::error::Could not read the commit of '$RELEASE_BRANCH'."; exit 1; }

reason=""
if [ "$status" = ahead ]; then
  if gh api -X PATCH "repos/$repo/git/refs/heads/$BRANCH" -f sha="$sha" -F force=false > /dev/null; then
    echo "'$BRANCH' moved forward to '$RELEASE_BRANCH' (${sha:0:7}, $ahead commit(s)); no new commit was made."
    summary "\`$BRANCH\` moved forward to \`$RELEASE_BRANCH\` (\`${sha:0:7}\`, $ahead commit(s))."
    exit 0
  fi
  echo "The fast-forward of '$BRANCH' was refused (see above). Opening a pull request instead."
  reason="the direct update of \`$BRANCH\` was refused. That usually means a ruleset protects \`$BRANCH\` and the workflow's token may not bypass it (the bots' GitHub App as bypass actor), or \`$BRANCH\` changed at that moment"
else
  echo "'$BRANCH' has $behind commit(s) that '$RELEASE_BRANCH' lacks: no fast-forward. Opening a pull request instead."
  reason="\`$BRANCH\` has $behind commit(s) that \`$RELEASE_BRANCH\` doesn't have, merged while the release ran or since an earlier release"
fi

# The pull request's branch: the release branch's commit under a name of its
# own. The bots skip bot-suggest/* branches, and the branch clean-up removes
# it once the pull request is closed.
head="bot-suggest/update-$BRANCH/${sha:0:7}"
existing="$(gh api "repos/$repo/pulls?state=open&base=$BRANCH&head=$owner:$head" --jq '.[0].number // empty')"
if [ -n "$existing" ]; then
  echo "Pull request #$existing already brings '$RELEASE_BRANCH' (${sha:0:7}) into '$BRANCH'."
  summary "Pull request #$existing already brings \`$RELEASE_BRANCH\` into \`$BRANCH\`."
  exit 0
fi

# A branch left from an earlier run is at the same commit (its name holds
# the commit), so "already exists" is fine.
if ! gh api -X POST "repos/$repo/git/refs" -f ref="refs/heads/$head" -f sha="$sha" > /dev/null 2> create-ref.err; then
  if ! grep -qi 'already exists' create-ref.err; then
    cat create-ref.err >&2; rm -f create-ref.err
    echo "::error::'$BRANCH' could not be brought up to date with '$RELEASE_BRANCH': the branch '$head' for a pull request could not be created."
    exit 1
  fi
fi
rm -f create-ref.err

body="The last release left commits on \`$RELEASE_BRANCH\` that \`$BRANCH\` doesn't have: the merge commit of the release pull request and, after a release, the commit with the new version. \`$BRANCH\` could not simply be moved forward to them: $reason.

**Merge this pull request with a merge commit**, not squashed or rebased: only then does \`$BRANCH\` hold \`$RELEASE_BRANCH\`'s commits, and the next release pull request merges cleanly.

If it shows conflicts, resolve them here, on this pull request's branch. It is a copy of \`$RELEASE_BRANCH\` at \`${sha:0:7}\`; \`$RELEASE_BRANCH\` itself is not changed."

if ! number="$(gh api -X POST "repos/$repo/pulls" -f title="chore: bring $BRANCH up to date with $RELEASE_BRANCH" \
    -f head="$head" -f base="$BRANCH" -f body="$body" --jq '.number')"; then
  echo "::error::'$BRANCH' could not be brought up to date with '$RELEASE_BRANCH': opening the pull request from '$head' failed."
  exit 1
fi

echo "::warning::'$BRANCH' could not be moved forward to '$RELEASE_BRANCH'. Pull request #$number brings it up to date: merge it with a merge commit."
summary "\`$BRANCH\` could not be moved forward to \`$RELEASE_BRANCH\`. Pull request #$number brings it up to date: merge it with a merge commit."
