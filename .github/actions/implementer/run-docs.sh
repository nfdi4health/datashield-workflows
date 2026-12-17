#!/usr/bin/env bash
# Around the documentation step at the end of a run
# (prompts/implementer-roxygen.md). Usage: run-docs.sh scope|verdict, with
# START = the commit before that step.
#   scope    keeps its commits only if the step finished (AGENT_OUTCOME) and they change nothing but `#'` lines in
#            R/, man/ and the RoxygenNote in DESCRIPTION; keeps a copy of
#            the checks before it. Output changed=true|false.
#   verdict  after the checks ran again: if they pass no longer, the
#            documentation commits are dropped and the earlier checks
#            restored.
# Writes .agent/docs.md for the pull request. Never fails the step.
#
# A pair run (PAIR=true, the server package in .agent/server, SERVER_START
# its commit before the step): the same rules for the server package's
# commits, with its own .agent/server/.agent/docs.md. `changed` is true if
# either package's documentation changed; the verdict is one for both (the
# checks cover both), so a failing check drops both packages' commits.
set -uo pipefail
mode="${1:-scope}"
START="${START:-}"
SERVER_START="${SERVER_START:-}"
pair=false
if [ "${PAIR:-}" = true ] && [ -d .agent/server/.git ]; then pair=true; fi

# Both functions work on the package in the current directory.
drop() {
  git reset -q --hard "$1"
  echo "$2" > .agent/docs.md
}

# Prints true if documentation commits since $1 are kept, else false.
scope_here() {
  local start="$1" files bad bad_lines
  mkdir -p .agent
  if [ "${AGENT_OUTCOME:-success}" != success ]; then
    drop "$start" "The documentation step didn't finish, so its work was left out."
    echo false
    return
  fi
  if [ "$(git rev-parse HEAD)" = "$start" ]; then
    echo "The documentation needed no update." > .agent/docs.md
    echo false
    return
  fi
  files="$(git diff --name-only "$start" HEAD)"
  bad="$(grep -vE '^(R/[^/]+\.[Rr]|man/[^/]+\.Rd|DESCRIPTION)$' <<< "$files" || true)"
  # Changed lines in R/ must be roxygen lines, in DESCRIPTION the RoxygenNote.
  bad_lines="$(git diff -U0 "$start" HEAD -- R DESCRIPTION | grep -E '^[-+][^-+]' | grep -vE "^[-+][[:space:]]*#'|^[-+]RoxygenNote:" || true)"
  if [ -n "$bad" ] || [ -n "$bad_lines" ]; then
    drop "$start" "The documentation step changed more than documentation, so its work was left out."
    echo false
    return
  fi
  # shellcheck disable=SC2016 # backticks are Markdown
  echo "The documentation step updated: $(sed 's/^/`/; s/$/`/' <<< "$files" | paste -sd ' ')." > .agent/docs.md
  echo true
}

keep_checks() {
  local f
  for f in checks.md checks.json; do [ -f ".agent/$f" ] && cp ".agent/$f" ".agent/before-docs-$f"; done
}

restore_checks() {
  local f
  for f in checks.md checks.json; do [ -f ".agent/before-docs-$f" ] && cp ".agent/before-docs-$f" ".agent/$f"; done
}

if [ "$mode" = scope ]; then
  changed="$(scope_here "$START")"
  if [ "$pair" = true ]; then
    server_changed="$(cd .agent/server && scope_here "$SERVER_START")"
    [ "$server_changed" = true ] && changed=true
  fi
  if [ "$changed" = true ]; then
    keep_checks
    [ "$pair" = true ] && (cd .agent/server && keep_checks)
  fi
  echo "changed=$changed" >> "${GITHUB_OUTPUT:-/dev/null}"
  exit 0
fi

# verdict
before_ok="$(jq -r '.ok' .agent/before-docs-checks.json 2> /dev/null || echo true)"
now_ok="$(jq -r '.ok' .agent/checks.json 2> /dev/null || echo true)"
if [ "$before_ok" = true ] && [ "$now_ok" != true ]; then
  message="The documentation update made the checks fail, so it was left out; the documentation needs a look by hand."
  drop "$START" "$message"
  restore_checks
  if [ "$pair" = true ]; then
    (cd .agent/server && drop "$SERVER_START" "$message" && restore_checks)
  fi
fi
exit 0
