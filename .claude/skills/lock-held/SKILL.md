---
name: lock-held
description: The lock chain across hypatia-tile/emacs-flake, hypatia-tile/nix-packages and this repository stopped — a lock PR that a required check held, an update run that failed and opened no PR, or a notice on the lock-chain status issue — so find where it stopped and why, say what explains it, and hand the owner the one step that moves it on (a re-run, a merge, a deferral, a fix). Also names the check after the owner's switch. Use when the owner asks about the weekly locks or a held lock PR, or a session starts with a lock-chain notice or a "switch is waiting" message. The owner may phrase this in Japanese ("週次のlock", "lock PRが止まっている").
---

# lock-held

The three lock updates run as one chain (ADR 0040). Each one's PR merges
itself once its required checks pass, and its merge starts the next:

| Repository | Update workflow | Lock branch | Merged by |
|---|---|---|---|
| hypatia-tile/emacs-flake | `update.yml`, Fridays 06:00 JST | `update-flake-lock` | squash |
| hypatia-tile/nix-packages | `update-flake-lock.yml`, started by emacs-flake | `update_flake_lock_action` | rebase |
| this repository | `update-flake-lock.yml`, started by nix-packages | `update_flake_lock_action` | rebase |

The workflows comment on the open issue labelled `lock-chain` when something
stops, and when a new lock lands here, which means a switch is waiting. A
session sees the second through the `SessionStart` hook
(`bin/running-main-check.sh --hook`).

This skill is for when the chain stopped. A chain that runs through needs
nothing from a session but the post-switch check at the end.

## Steps

1. **Find where it stopped.** Go in chain order, and stop at the first
   repository that is not done.
   - The newest comments on the `lock-chain` issue:
     `gh issue list --label lock-chain --state open --json number` and then
     `gh issue view <n> --comments`.
   - Each repository's open lock PR and its checks:
     `gh pr list -R <repo> --head <lock branch> --state open --json number,headRefOid,autoMergeRequest`
     and `gh pr checks <n> -R <repo>`.
   - Each update workflow's latest run:
     `gh run list -R <repo> --workflow <file> --limit 1`.

   No open PR and a green run means that link is done, or had nothing to
   update. A PR without `autoMergeRequest` was not opened by the chain:
   treat it as any PR.

2. **Name the cause.** Read the failed check's log
   (`gh run view <run> -R <repo> --log-failed`) and the job summary, and
   match it to a row below. Each row ends in the step to hand over.

   | What failed | Cause | What moves it on |
   |---|---|---|
   | Jobs annotated "was not acquired by Runner", after the automatic re-runs | GitHub's macOS capacity | `! gh run rerun <run> --failed -R <repo>` |
   | The update run's push: `Permission … denied to …[bot]` (403), on a branch the run created fresh | The App lacks "Contents: Read and write", or the installation has not accepted a changed permission (2026-12-06) | The owner fixes it in the App's settings and accepts it under the installation's "Configure", then `! gh workflow run <file> -R <repo>` |
   | The same 403, when the lock branch already existed | Possibly the branch is older than a workflow change on `main`: moving it changes `.github/workflows/`, which the App has no permission for | `! gh pr close <n> -R <repo> --delete-branch`, then start the update again with `! gh workflow run <file> -R <repo>` |
   | emacs-flake's update run, at the frame-transparency check | The patch no longer applies (hypatia-tile/emacs-flake#2) | A change in emacs-flake, from a session in that checkout (ADR 0039) |
   | `Lock PR: flake.lock only` | The workflow misfired | Stop and report; nothing to merge |
   | `Lock PR: Emacs in hypatia-emacs.cachix.org` | The PR's `nixpkgs` asks for an Emacs that emacs-flake has not built | Step 3 |
   | `Lock PR: vulns reports nothing blocking` | A finding the bump does not fix | Step 4 |
   | `Lock PR: closure diff` | Something added or removed | Step 5 |
   | A gate (lint, format, build) | Usually the new toolchain from the bump (ADR 0032); still a finding | A fix on its own branch in that repository: this one here, nix-packages through its sub-agent (`AGENTS.md`) |

3. **An Emacs cache miss.** Compare the `nixpkgs` revisions:
   `nix flake metadata --json github:hypatia-tile/<repo>/<sha>` for the held
   PR's head and for emacs-flake's `main`. The overlay builds Emacs from the
   consumer's `nixpkgs`, so the Emacs is cached only when emacs-flake built
   it from the same one (#346). Usually emacs-flake's update has not run on
   that revision yet: hand over `! gh workflow run update.yml -R hypatia-tile/emacs-flake`.
   Its merge starts nix-packages' update again, which updates the held PR
   and runs its checks again.

4. **A vulns finding.** Read the job's output: it lists the finding as
   `vulns` does locally. Settle it as `vuln-triage` says. The deferral goes
   in the repository whose `vulns` run failed, by that repository's rules:
   nix-packages' through its sub-agent (ADR 0038). Once it is merged, hand
   over the re-run of the failed job.

5. **A closure-diff hold.** The job summary lists each addition and
   removal, beside the renames and version changes that passed. Explain
   each one:
   - nix-packages' own merged changes, when the PR moves that input:
     `git -C "$(ghq list -p hypatia-tile/nix-packages)" log --oneline <old>..<new>`,
     with `<old>` and `<new>` from `gh pr diff <n> -R <repo>`. A package
     added through `config-change` is held here by design: it is an
     addition.
   - an upstream change in `nixpkgs`: a package split, renamed or dropped,
     found in the nixpkgs commits between the two revisions.
   - an upstream change in nix-darwin or Home Manager, found in their
     commits between the two revisions. dotfiles-mac#375 held
     `launchd-certificate: ∅ → ε`, which Home Manager's
     "launchd: provide standalone certificate fallback" added: it wraps
     each launchd agent's command in a script.

   Investigate by flake reference or in a detached worktree, never in a
   sibling checkout and never with `gh pr checkout` (#334):
   `nix build -o <dir>/old github:hypatia-tile/<repo>/<base>#<attr>`, the
   same for the head, then `nix store diff-closures`. Here the attribute is
   `darwinConfigurations.<host>.system`; in nix-packages
   `checks.aarch64-darwin.darwin`.

   When every line is explained, report the explanations and hand over the
   merge, with the repository's method from the table and `--admin`: for
   example `! gh pr merge <n> -R hypatia-tile/nix-packages --rebase --admin`.
   The failed check blocks every other merge; each repository's ruleset
   lets the admin role bypass it only through a pull request, so `--admin`
   is the one way a held PR merges and a direct push to `main` stays
   refused. Never
   `--squash` for nix-packages or here, so the lock commit survives
   (ADR 0011). When a line is not explained, the PR stays held: say what is
   unexplained. Holding a week costs nothing; the next run supersedes it.

6. **After the owner's switch, name the check.** Driven by what moved: the
   daily tools whose version changed in this repository's last lock PR
   (its closure-diff job summary lists them). Start each and confirm it
   reports the new version; Neovim starts clean against its shipped
   `lazy-lock.json`. Use the actual names, not a generic instruction, and
   only for what is in the profile: a tool the shell takes from `/usr/bin`
   did not move. `bin/running-main-check.sh` confirms the machine is on
   `main`.

## Rules

- Never push, merge, approve a run, or switch. Those are the owner's,
  handed over as `! …`.
- Never write into a sibling checkout. nix-packages is changed only through
  its sub-agent, and emacs-flake only from a session in its checkout
  (ADR 0038, ADR 0039).
- Never run `nix flake update`; builds pass `--no-update-lock-file` or
  `--no-write-lock-file`.
- A real failure is a reason to hold, not to re-run until it passes. Only a
  capacity failure is re-run.
- Merged is not applied. Until the owner switches, the machine runs the old
  closure; say so.
