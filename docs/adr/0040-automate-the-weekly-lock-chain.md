# 0040. Automate the weekly lock chain: a GitHub App, required checks and auto-merge

- Status: Proposed
- Date: 2026-12-05

## Context

What reaches this Mac moves through three weekly lock PRs: emacs-flake's
(Fridays), nix-packages' (Saturdays) and this repository's move of its
`nix-packages` input (Sundays). Every merge is the owner's (ADR 0011,
ADR 0012, ADR 0018, ADR 0036), and a session reviews each PR first
(`lock-review`, `sibling-lock-review`, `weekly-locks`; ADR 0039).

The round that brought nodejs 24.22.3, a security release
(hypatia-tile/nix-packages#5), ran from 2026-11-30 to 2026-12-04. It needed
about twenty manual steps from the owner (#367):

- CI started only after a close/reopen or an approved run, three times,
  because a PR opened with `GITHUB_TOKEN` starts no workflow (#345,
  hypatia-tile/nix-packages#20, hypatia-tile/emacs-flake#8);
- two jobs were never given a macOS arm64 runner and had to be re-run;
- nix-packages' bump was held because emacs-flake had not yet built the
  Emacs its `nixpkgs` asked for: the three updates run on separate days,
  each against what its upstream had then;
- three session reviews, three merges, about six deferral and issue
  updates while the fix waited for the channel and then for the chain, and
  the switch.

None of these steps added a feature. The review steps check things a
machine can check: the diff is `flake.lock` only, the gates pass, the Emacs
is cached, `vulns` reports nothing blocking, and the closure moves only
where the inputs moved. The owner decided on 2026-12-05 that everything
that adds no feature should be automatic, that the switch stays manual, and
that a GitHub App should open the PRs (#367).

## Decision

1. **Lock-update PRs merge themselves.** In emacs-flake, nix-packages and
   this repository, a PR that a weekly or chained update opens is set to
   auto-merge by rebase, so the lock commit survives (ADR 0011). It merges
   when every required check passes. This covers those `flake.lock`
   updates only. Every other PR, including one that adds or removes a
   package, and every PR an agent opens, is still merged by the owner
   (ADR 0036).
2. **A GitHub App opens the update PRs.** It is installed on the three
   repositories only, with the permissions the update workflows need. Each
   run mints a token that expires within the hour, so the PRs start CI
   without a close/reopen or an approval. Its private key lives only in
   GitHub's repository secrets (ADR 0009).
3. **The update runs as one chain.** emacs-flake's weekly update starts it.
   When its lock PR merges, that triggers nix-packages' update, and that
   merge triggers this repository's. Each step builds against the
   `nixpkgs` the step before it merged.
4. **The review becomes required checks.** Each repository's lock PR
   requires:
   - the diff touches `flake.lock` only;
   - the existing gates;
   - for nix-packages and this repository, this host's Emacs is in
     hypatia-emacs.cachix.org;
   - `vulns` reports nothing blocking;
   - the closure diff has no additions or removals that the moved inputs
     do not explain. How this is decided mechanically is *TBD*.

   A failing check leaves the PR open and notifies the owner. Where the
   notification goes is *TBD*.
5. **A job that never got a runner is retried automatically**, a bounded
   number of times. The bound, and what happens after it, are *TBD*.
6. **A security fix starts the chain at once.** When `vulns` finds a
   fix that is already in `nixpkgs-unstable`, the chain runs without waiting
   for the weekly schedule (relates to hypatia-tile/nix-packages#8).
7. **The switch stays manual** (ADR 0003, unchanged). A merge in this
   repository tells the owner that a switch is waiting.

This supersedes, for lock-update PRs only: ADR 0011's and ADR 0012's
"merging is always manual", ADR 0018's post-cutover lock policy, and
ADR 0036's statement that merging is the owner's. What becomes of
`lock-review`, `sibling-lock-review` and `weekly-locks` is *TBD*: removed,
or kept for a PR a check held.

## Consequences

- The owner's weekly work becomes the switch, plus any PR a check holds.
  A security fix that reaches `nixpkgs-unstable` reaches the host as soon as
  the chain finishes and the owner switches, so most deferrals are no
  longer needed.
- A version change now reaches `main` with no person reading the closure
  diff. What the checks do not catch reaches the owner's next switch. The
  switch, and the generation rollback it keeps, are the remaining safety
  net.
- The GitHub App is a new credential that can write to three repositories.
  It is scoped to them, its tokens are short-lived, and its key is never in
  a repository, but rotating or revoking it is now part of operating these
  repositories.
- The checks run on every lock PR, so CI does what a session did by hand,
  including building this host's system in nix-packages' CI. That costs
  runner minutes and is exposed to the same macOS arm64 capacity limits;
  the retry in decision 5 is for that.
- Branch protection in the three repositories must allow the App's
  auto-merge. That changes repository settings, which are the owner's to
  change.
