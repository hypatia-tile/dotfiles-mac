---
name: lock-held
description: Repair what bin/remote-state-check.sh reported — a lock PR that a required check held, an update run that failed and opened no PR, in hypatia-tile/emacs-flake, hypatia-tile/nix-packages or this repository, or failed CI on main — by naming the cause and handing the owner the one step that moves it on (a re-run, a merge, a deferral, a fix, a restarted update). Also names the check after the owner's switch. Use when the owner asks to deal with such a finding or about the weekly locks, or after a "switch is waiting" message. The owner may phrase this in Japanese ("週次のlock", "lock PRが止まっている").
---

# lock-held

The three lock updates run as one chain (ADR 0040). Each one's PR merges
itself once its required checks pass, and its merge starts the next:

| Repository | Update workflow | Lock branch | Merged by |
|---|---|---|---|
| hypatia-tile/emacs-flake | `update.yml`, Fridays 06:00 JST | `update-flake-lock` | squash |
| hypatia-tile/nix-packages | `update-flake-lock.yml`, started by emacs-flake | `update_flake_lock_action` | rebase |
| this repository | `update-flake-lock.yml`, started by nix-packages | `update_flake_lock_action` | rebase |

Noticing is not this skill's job (ADR 0042): `bin/remote-state-check.sh`
reports each finding at session start, and the owner decides when to act.
This skill repairs one finding once asked. A chain that runs through needs
nothing from a session but the post-switch check at the end.

## Steps

1. **Start from the finding.** Its line names the repository, the PR or
   run, and the command to look at it; run `bin/remote-state-check.sh` if
   the session has none. With findings in more than one repository, repair
   the earliest in chain order first: its merge starts the next update.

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
   | A gate (lint, format, build, nvim) | Usually the new toolchain from the bump (ADR 0032); still a finding | Step 6 |
   | CI on `main` | A merged change broke a gate | Step 6, its first half: a fix on its own branch |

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

6. **A failed gate.** The fix never goes on the lock branch: `Lock PR:
   flake.lock only` refuses anything else there, and the PR would merge
   itself with a change nobody reviewed.
   - **First**, fix it on its own branch in that repository: here as any change,
     nix-packages through its sub-agent (`AGENTS.md`). Reproduce with the
     PR's toolchain, built by flake reference
     (`github:hypatia-tile/<repo>/<head sha>`). The fix PR goes through
     `ship-pr`, and the owner merges it.
   - **Then**, once it is merged, hand over the restart:
     `! gh pr close <n> -R <repo> --delete-branch` and
     `! gh workflow run <file> -R <repo>`. The fresh lock PR is tested
     against a `main` that has the fix; re-running the held PR's jobs
     would test the old one. It takes the newest inputs, so it may carry
     a few more updates than the closed one.

7. **After the owner's switch, name the check.** Driven by what moved: the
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
