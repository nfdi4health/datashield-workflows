#!/usr/bin/env bash
# Writes ok=true|false (or ok=retry: the collaborators could not be read
# and another token is to be tried, LAST_TRY != true) to $GITHUB_OUTPUT.
# Env: LOGINS (optional), ACTOR, GITHUB_REPOSITORY, GH_TOKEN, LAST_TRY.
# Never "true" on a failed lookup.
set -uo pipefail

answer() { echo "ok=$1" >> "$GITHUB_OUTPUT"; exit 0; }
refuse() {
  echo "::notice::Not run on the subscription: $1"
  answer false
}

if [ -n "${LOGINS:-}" ]; then
  for login in $(tr ',' ' ' <<< "$LOGINS"); do
    [ "$login" = "$ACTOR" ] && answer true
  done
  refuse "$ACTOR is not in subscription-logins."
fi

if [ -z "${GH_TOKEN:-}" ]; then
  refuse "no token to read the repository's collaborators; list the logins in subscription-logins."
fi

owner_type="$(gh api "repos/$GITHUB_REPOSITORY" --jq '.owner.type' 2> /dev/null)" || owner_type=""
case "$owner_type" in
  User)
    [ "$ACTOR" = "${GITHUB_REPOSITORY%%/*}" ] && answer true
    refuse "$ACTOR is not the repository's owner (subscription-logins)."
    ;;
  Organization)
    if admins="$(gh api --paginate "repos/$GITHUB_REPOSITORY/collaborators?affiliation=direct&permission=admin&per_page=100" --jq '.[].login' 2> /dev/null)"; then
      grep -qxF "$ACTOR" <<< "$admins" && answer true
      refuse "$ACTOR is not a direct admin of this repository (subscription-logins)."
    fi
    [ "${LAST_TRY:-true}" = "true" ] || answer retry
    refuse "the repository's admins could not be read; list the logins in subscription-logins."
    ;;
  *)
    [ "${LAST_TRY:-true}" = "true" ] || answer retry
    refuse "the repository could not be read; list the logins in subscription-logins."
    ;;
esac
