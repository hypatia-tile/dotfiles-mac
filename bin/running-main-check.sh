#!/usr/bin/env bash
# Is this machine running `main`?
#
# ADR 0022 allows switching from a feature branch, including from a dirty
# working tree, so that a change can be tried before it is shipped. The
# invariant it keeps is only about the resting state: once a change is merged,
# the machine is switched from `main`. This check is what makes that
# mechanically verifiable instead of remembered.
#
# It builds `main` specifically — not the working tree, which is what a bare
# `nix build .#…` would use — and compares the result with the running system.
# Equal means the machine is running `main`.
#
# Not part of `preflight`: that runs while being on a branch is expected, where
# this check would fire on every ordinary run. Use it after merging, which is
# where the `ship-pr` skill names it.
#
# With --hook it is the Claude Code SessionStart hook of ADR 0040,
# decision 7: lock PRs now merge themselves, so a switch can be waiting
# without the owner having merged anything. It fetches origin's `main`
# rather than reading the local branch, which the owner may not have pulled,
# and evaluates the system's store path instead of building it, so that a
# session starts in seconds. It prints only when a switch is waiting, and
# always exits 0: a session must start whatever this finds.
#
# Usage: bin/running-main-check.sh [--hook]
# Exit:  0 running `main`; 1 drifted; 2 could not tell (always 0 with --hook)
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
flake="git+file://${repo_root}?ref=refs/heads/main"

if [ "${1-}" = --hook ]; then
  # A failed fetch leaves the last fetched origin/main, which is still worth
  # comparing with.
  git -C "$repo_root" fetch --quiet origin main 2>/dev/null || true
  flake="git+file://${repo_root}?ref=refs/remotes/origin/main"
  host=$(
    nix eval --raw --no-update-lock-file "${flake}#darwinConfigurations" \
      --apply 'cs: builtins.head (builtins.attrNames cs)' 2>/dev/null
  ) || exit 0
  main=$(
    nix eval --raw --no-update-lock-file \
      "${flake}#darwinConfigurations.${host}.system.outPath" 2>/dev/null
  ) || exit 0
  running=$(readlink /run/current-system 2>/dev/null) || exit 0
  if [ "$running" != "$main" ]; then
    echo "A switch is waiting: this machine is not running origin/main."
    echo "  running:     $running"
    echo "  origin/main: $main"
    echo "Tell the owner, who pulls main and switches:"
    echo "  git switch main && git pull --ff-only && sudo darwin-rebuild switch --flake .#${host}"
    echo "Expected only while a branch is being tried (ADR 0022)."
  fi
  exit 0
elif [ $# -ne 0 ]; then
  echo "usage: $(basename "$0") [--hook]" >&2
  exit 2
fi

# Ask the flake for the host rather than deriving it from a filename: the
# attribute is the `hostname` inside hosts/*.nix, which need not match the
# file's basename (it is capitalised, the file is not), and guessing gets it
# wrong.
if ! host=$(
  nix eval --raw --no-update-lock-file "${flake}#darwinConfigurations" \
    --apply 'cs: builtins.head (builtins.attrNames cs)' 2>/dev/null
); then
  echo "running-main-check: cannot evaluate darwinConfigurations on main" >&2
  exit 2
fi

running=$(readlink /run/current-system || true)
if [ -z "$running" ]; then
  echo "running-main-check: cannot read /run/current-system" >&2
  exit 2
fi

# `git+file://…?ref=refs/heads/main` pins the evaluation to the committed
# branch, so an experimental switch in progress does not make this pass.
if ! built=$(
  nix build "${flake}#darwinConfigurations.${host}.system" \
    --no-link --print-out-paths --no-update-lock-file 2>/dev/null
); then
  echo "running-main-check: could not build ${host} from main" >&2
  exit 2
fi

if [ "$running" = "$built" ]; then
  echo "running-main-check: PASS — the machine is running main"
  echo "  $running"
  exit 0
fi

echo "running-main-check: DRIFTED — the machine is not running main" >&2
echo "  running: $running" >&2
echo "  main:    $built" >&2
echo >&2
echo "Expected while a change is still being tried. After a merge it means the" >&2
echo "switch from main has not happened yet:" >&2
echo "  sudo darwin-rebuild switch --flake .#${host}" >&2
exit 1
