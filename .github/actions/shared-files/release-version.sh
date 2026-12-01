#!/usr/bin/env bash
# Prints the release of this repository a commit belongs to, for the
# provenance line of the bots' reports (provenance_footer()) and the
# analysis scripts' header:
#   v1.2.3              the commit is that release (a vX.Y.Z tag points to it);
#   v1.2.3 + 4 commits  the newest release it builds on, and how far ahead;
#   (nothing)           no release yet, or GitHub couldn't be asked.
# Usage: release-version.sh <commit>. Only full vX.Y.Z tags count (not the
# moving vX). Reads public data only: the tags (git ls-remote) and, for a
# commit that isn't a release, GitHub's compare API (GH_TOKEN if set).
# Never fails: an empty answer leaves the commit alone in the line.
set -uo pipefail

sha="${1:-}"
repo="${RELEASE_REPOSITORY:-nfdi4health/datashield-workflows}"
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || exit 0

# "<commit> <tag>" per release; an annotated tag's peeled line (^{}) names
# the commit, so it wins over the tag object's line.
tags="$(git ls-remote --tags "https://github.com/$repo" 'refs/tags/v*' 2> /dev/null \
  | awk '{ t = $2; sub("refs/tags/", "", t); peeled = sub(/\^\{\}$/, "", t)
           if (t ~ /^v[0-9]+\.[0-9]+\.[0-9]+$/ && (peeled || !(t in c))) c[t] = $1 }
         END { for (t in c) print c[t], t }' \
  | sort -k2,2Vr)"
[ -n "$tags" ] || exit 0

exact="$(awk -v s="$sha" '$1 == s { print $2; exit }' <<< "$tags")"
if [ -n "$exact" ]; then
  echo "$exact"
  exit 0
fi

# The newest release the commit builds on (a branch may start from an
# older one); at most five releases asked.
auth=()
[ -n "${GH_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $GH_TOKEN")
while read -r _ tag; do
  [ -n "$tag" ] || continue
  answer="$(curl -sf --max-time 10 "${auth[@]}" -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/$repo/compare/$tag...$sha" 2> /dev/null)" || exit 0
  status="$(jq -r '.status // empty' <<< "$answer")"
  ahead="$(jq -r '.ahead_by // 0' <<< "$answer")"
  case "$status" in
    identical) echo "$tag"; exit 0 ;;
    ahead) echo "$tag + $ahead commit$([ "$ahead" = 1 ] || echo s)"; exit 0 ;;
  esac
done < <(head -n 5 <<< "$tags")
exit 0
