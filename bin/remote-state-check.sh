#!/usr/bin/env bash
# Does anything on GitHub need the owner? (ADR 0042, #396)
#
# Lock PRs merge themselves (ADR 0040), so the lock chain changes while no
# session runs, and nothing else says when it stops. This reads the state
# itself, not the lock-chain issue's notices, which stay after the state they
# describe is resolved:
#   - each repository's open lock PR, held when a check on it failed; a PR
#     whose checks are still running is not held yet;
#   - each repository's latest update run, when it failed;
#   - the latest finished CI run on this repository's main, when it failed.
#
# It only reports. How a finding is repaired is lock-held's.
#
# With --hook it is a Claude Code SessionStart hook beside
# running-main-check.sh: it prints only when it finds something or cannot
# check, and always exits 0, because a session must start whatever this finds.
#
# Usage: bin/remote-state-check.sh [--hook]
# Exit:  0 nothing found; 1 something needs the owner; 2 could not check
#        (always 0 with --hook)
set -uo pipefail

hook=false
if [ "${1-}" = --hook ]; then
  hook=true
elif [ $# -ne 0 ]; then
  echo "usage: $(basename "$0") [--hook]" >&2
  exit 2
fi

# repository, lock branch, update workflow: the chain in ADR 0040's order.
chain=(
  "hypatia-tile/emacs-flake update-flake-lock update.yml"
  "hypatia-tile/nix-packages update_flake_lock_action update-flake-lock.yml"
  "hypatia-tile/dotfiles-mac update_flake_lock_action update-flake-lock.yml"
)
here=hypatia-tile/dotfiles-mac

findings=()
unchecked=()

if ! command -v gh >/dev/null 2>&1; then
  unchecked+=("anything: gh is not on PATH")
fi

failed='FAILURE|TIMED_OUT|CANCELLED|ACTION_REQUIRED|STARTUP_FAILURE'

if [ ${#unchecked[@]} -eq 0 ]; then
  for link in "${chain[@]}"; do
    read -r repo branch workflow <<<"$link"
    name=${repo#*/}

    # The lock PR: held when any check on it ended in a failure.
    if prs=$(gh pr list -R "$repo" --head "$branch" --state open \
      --json number,statusCheckRollup \
      --jq ".[] | [.number, ([.statusCheckRollup[] | select((.conclusion // .state // \"\") | test(\"^($failed)$\")) | .name] | join(\", \"))] | @tsv" 2>/dev/null); then
      while IFS=$'\t' read -r number checks; do
        [ -n "$number" ] && [ -n "$checks" ] || continue
        findings+=("The $name lock PR #$number is held: $checks. See: gh pr checks $number -R $repo")
      done <<<"$prs"
    else
      unchecked+=("the $name lock PR")
    fi

    # The latest update run: a failure here opens no PR, so nothing else shows it.
    if run=$(gh run list -R "$repo" --workflow "$workflow" --limit 1 \
      --json databaseId,conclusion \
      --jq '.[] | select(.conclusion == "failure") | .databaseId' 2>/dev/null); then
      [ -n "$run" ] &&
        findings+=("The $name update run failed and opened no PR. See: gh run view $run -R $repo --log-failed")
    else
      unchecked+=("the $name update run")
    fi
  done

  # main itself: the latest finished CI run on a push to it.
  if run=$(gh run list -R "$here" --workflow ci.yml --branch main --event push \
    --status completed --limit 1 --json databaseId,conclusion \
    --jq '.[] | select(.conclusion == "failure") | .databaseId' 2>/dev/null); then
    [ -n "$run" ] &&
      findings+=("CI failed on main. See: gh run view $run -R $here --log-failed")
  else
    unchecked+=("CI on main")
  fi
fi

if [ ${#findings[@]} -gt 0 ]; then
  echo "Remote state needs the owner (ADR 0042). Report it in the first reply, then go on with the owner's request; lock-held repairs it if the owner asks:"
  printf '  %s\n' "${findings[@]}"
fi
if [ ${#unchecked[@]} -gt 0 ]; then
  joined=$(printf '%s, ' "${unchecked[@]}")
  echo "remote-state-check: could not check ${joined%, } (not the same as nothing found)."
fi

$hook && exit 0
[ ${#findings[@]} -gt 0 ] && exit 1
[ ${#unchecked[@]} -gt 0 ] && exit 2
exit 0
