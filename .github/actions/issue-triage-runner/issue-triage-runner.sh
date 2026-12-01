#!/usr/bin/env bash
# Triage in the runner (issue-triage-runner.yml): works through the issues
# the targets' triage handed over, on the runner's Claude subscription.
# COMMAND=list writes count=<n> (anything to do?); COMMAND=run triages.
#
# The work list: the issue this run was started for (REQUEST_REPOSITORY,
# REQUEST_ISSUE), then every open issue of the targets carrying
# WAITING_LABEL (held back by the daily limit), oldest first. Per issue:
#   - its repository must be in TARGETS (a JSON map, owner/name -> settings);
#   - open, not a pull request, not approved (APPROVAL_LABEL); otherwise the
#     waiting label comes off;
#   - a request (REQUEST=true) counts only if TRIAGE_LABEL is still on the
#     issue and the newest `labeled` event for it is by a login in
#     ALLOWED_LOGINS (exact). The label comes off afterwards, also when the
#     request is refused: it asks for one run;
#   - a started issue that got a triage after REQUESTED_AT is skipped: two
#     starts for the same issue waited in the queue;
#   - the daily limit per repository (its "daily-limit", else DAILY_LIMIT;
#     0: none): triage comments by APP_LOGIN in the last 24 hours, requests
#     left out. At the limit the issue gets WAITING_LABEL and waits for a
#     later run (the caller's daily schedule).
# At most MAX_PER_RUN triages per run (a request always runs); the rest
# gets the waiting label. A triage is
# TRIAGE_COMMAND with TRIAGE_REPOSITORY, ISSUE_NUMBER, TRIAGE_REQUEST,
# TRIAGE_DATASHIELD and TRIAGE_SERVER set. A failed triage (most often the
# subscription's usage limit) gets the waiting label once, and the run stops
# there: the issues after it get the label too instead of failing one by one
# against the same limit. A later run (the daily schedule) tries them again.
# An issue that fails a second time, already labelled, loses the label with
# a warning: a lasting failure doesn't spend the subscription every day; a
# person can ask again with TRIAGE_LABEL. The run fails either way.
# Issue text never reaches this script: only numbers, labels and logins.
set -euo pipefail

: "${TARGETS:?}" "${GH_TOKEN:?}"
COMMAND="${COMMAND:-run}"
DAILY_LIMIT="${DAILY_LIMIT:-20}"
MAX_PER_RUN="${MAX_PER_RUN:-10}"
APPROVAL_LABEL="${APPROVAL_LABEL:-bot-proceed}"
TRIAGE_LABEL="${TRIAGE_LABEL:-bot-triage}"
WAITING_LABEL="${WAITING_LABEL:-bot-triage-waiting}"
TRIAGE_COMMAND="${TRIAGE_COMMAND:-Rscript .shared-workflows/R/triage_issue.R}"
OUT="${GITHUB_OUTPUT:-/dev/null}"

lower() { tr '[:upper:]' '[:lower:]' <<< "$1"; }
is_allowed() {
  local logins login
  read -r -a logins <<< "$(tr ',\n' '  ' <<< "${ALLOWED_LOGINS:-}")"
  for login in "${logins[@]}"; do [ "$login" = "$1" ] && return 0; done
  return 1
}
in_targets() { jq -e --arg r "$1" 'has($r)' <<< "$TARGETS" > /dev/null; }
setting() { jq -r --arg r "$1" --arg k "$2" '.[$r][$k] // empty | tostring' <<< "$TARGETS"; }
encode() { jq -rn --arg v "$1" '$v | @uri'; }
remove_label() {  # remove_label <repo> <issue> <label>
  gh api -X DELETE "repos/$1/issues/$2/labels/$(encode "$3")" > /dev/null 2>&1 || true
}
add_label() {
  gh api -X POST "repos/$1/issues/$2/labels" -f "labels[]=$3" > /dev/null
}

# The work list, one "repo issue request requested_at" per line.
work="$(mktemp)"
trap 'rm -f "$work"' EXIT
if [ -n "${REQUEST_REPOSITORY:-}" ] && [ -n "${REQUEST_ISSUE:-}" ]; then
  [[ "$REQUEST_ISSUE" =~ ^[0-9]+$ ]] || { echo "::error::Not an issue number: $REQUEST_ISSUE"; exit 1; }
  if in_targets "$REQUEST_REPOSITORY"; then
    request=false; [ "${REQUEST:-}" = true ] && request=true
    echo "$REQUEST_REPOSITORY $REQUEST_ISSUE $request ${REQUESTED_AT:--}" >> "$work"
  else
    echo "::warning::$REQUEST_REPOSITORY is not one of this runner's targets: not triaged."
  fi
fi
for repo in $(jq -r 'keys[]' <<< "$TARGETS"); do
  gh api --paginate "repos/$repo/issues?state=open&labels=$(encode "$WAITING_LABEL")&sort=created&direction=asc&per_page=100" \
    | jq -rs --arg r "$repo" 'add // [] | .[] | select(.pull_request | not) | "\($r) \(.number) false -"' >> "$work"
done
# One line per issue, the started one first.
awk '!seen[$1" "$2]++' "$work" > "$work.unique" && mv "$work.unique" "$work"

if [ "$COMMAND" = list ]; then
  echo "count=$(wc -l < "$work" | tr -d ' ')" >> "$OUT"
  echo "$(wc -l < "$work" | tr -d ' ') issue(s) to look at."
  exit 0
fi

since="$(date -u -d '24 hours ago' +%Y-%m-%dT%H:%M:%SZ)"
used() {  # triages by the App in the last 24 hours, requests left out
  gh api --paginate "repos/$1/issues/comments?since=$since&per_page=100" | jq -s --arg app "${APP_LOGIN:-}" --arg since "$since" '
    add // [] | map(select(.user.login == $app and .created_at >= $since
      and (.body | startswith("<!-- bot-triage:"))
      and ((.body | contains("<!-- bot-triage-request -->")) | not))) | length'
}

done_count=0
failed=0
stopped=false
while read -r repo number request requested_at; do
  [ -n "$repo" ] || continue
  if [ "$stopped" = true ]; then
    # After a failed triage: the rest waits for a later run.
    gh api "repos/$repo/issues/$number" | jq -e --arg l "$(lower "$WAITING_LABEL")" 'any(.labels[]; (.name | ascii_downcase) == $l)' > /dev/null \
      || add_label "$repo" "$number" "$WAITING_LABEL"
    [ "$request" = true ] && remove_label "$repo" "$number" "$TRIAGE_LABEL"
    echo "::notice::$repo#$number: left for a later run (a triage before it failed)."
    continue
  fi
  if [ "$request" != true ] && [ "$done_count" -ge "$MAX_PER_RUN" ]; then
    add_label "$repo" "$number" "$WAITING_LABEL"
    echo "::notice::$repo#$number: left for a later run (at most $MAX_PER_RUN triages per run)."
    continue
  fi
  issue="$(gh api "repos/$repo/issues/$number")"
  has_label() { jq -e --arg l "$(lower "$1")" 'any(.labels[]; (.name | ascii_downcase) == $l)' <<< "$issue" > /dev/null; }
  if [ -n "$(jq -r '.pull_request // empty' <<< "$issue")" ] || [ "$(jq -r .state <<< "$issue")" != open ] || has_label "$APPROVAL_LABEL"; then
    echo "$repo#$number: closed, approved or a pull request: no triage."
    has_label "$WAITING_LABEL" && remove_label "$repo" "$number" "$WAITING_LABEL"
    [ "$request" = true ] && remove_label "$repo" "$number" "$TRIAGE_LABEL"
    continue
  fi

  if [ "$request" = true ]; then
    by="$(gh api --paginate "repos/$repo/issues/$number/events?per_page=100" | jq -rs --arg l "$(lower "$TRIAGE_LABEL")" '
      add // [] | map(select(.event == "labeled" and ((.label.name // "") | ascii_downcase) == $l)) | last | .actor.login // ""')"
    if ! has_label "$TRIAGE_LABEL" || ! is_allowed "$by"; then
      echo "::warning::$repo#$number: the triage request isn't one (label gone, or set by a login not in allowed-logins)."
      remove_label "$repo" "$number" "$TRIAGE_LABEL"
      continue
    fi
  else
    if [ "$requested_at" != - ]; then
      newest="$(gh api --paginate "repos/$repo/issues/$number/comments?per_page=100" | jq -rs --arg app "${APP_LOGIN:-}" '
        add // [] | map(select((.user.login == $app or .user.login == "github-actions[bot]")
          and (.body | startswith("<!-- bot-triage:")))) | last | .created_at // ""')"
      if [ -n "$newest" ] && [[ "$newest" > "$requested_at" ]]; then
        echo "$repo#$number: triaged since this run was started: nothing to do."
        continue
      fi
    fi
    limit="$(setting "$repo" daily-limit)"; limit="${limit:-$DAILY_LIMIT}"
    if [ "$limit" -gt 0 ] && [ "$(used "$repo")" -ge "$limit" ]; then
      has_label "$WAITING_LABEL" || add_label "$repo" "$number" "$WAITING_LABEL"
      echo "::warning::$repo#$number held back: the daily limit of $limit triages for $repo is reached. A later run triages it."
      continue
    fi
  fi

  echo "::group::Triage $repo#$number"
  if TRIAGE_REPOSITORY="$repo" ISSUE_NUMBER="$number" TRIAGE_REQUEST="$request" \
     TRIAGE_DATASHIELD="$(setting "$repo" datashield)" TRIAGE_SERVER="$(setting "$repo" server)" \
     bash -c "$TRIAGE_COMMAND"; then
    done_count=$((done_count + 1))
    has_label "$WAITING_LABEL" && remove_label "$repo" "$number" "$WAITING_LABEL"
  else
    failed=$((failed + 1))
    stopped=true
    if has_label "$WAITING_LABEL"; then
      remove_label "$repo" "$number" "$WAITING_LABEL"
      echo "::warning::$repo#$number: the triage failed again; not retried. Ask with $TRIAGE_LABEL once the cause is fixed."
    else
      add_label "$repo" "$number" "$WAITING_LABEL"
      echo "::warning::$repo#$number: the triage failed (often the subscription's usage limit); a later run tries again."
    fi
  fi
  echo "::endgroup::"
  [ "$request" = true ] && remove_label "$repo" "$number" "$TRIAGE_LABEL"
done < "$work"

echo "triaged=$done_count" >> "$OUT"
echo "$done_count issue(s) triaged, $failed failed."
[ "$failed" = 0 ]
