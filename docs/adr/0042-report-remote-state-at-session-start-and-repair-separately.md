# 0042. Report remote state at session start, and repair it separately

- Status: Accepted
- Date: 2026-12-20

## Context

Lock-update PRs merge themselves (ADR 0040), so the lock chain changes
while no session runs. ADR 0040 says a failing check "leaves the PR open
and notifies the owner", and leaves where the notification goes *TBD*.
The workflows comment on the `lock-chain` issue (#370), but no session
reads it unasked. The only session-start check that reads remote state is
`bin/running-main-check.sh --hook`, which reports a waiting switch.

On 2026-12-20, #391 was held by two failed checks from 02:03Z, and a
session found it only because the owner asked about open PRs (#396).
Noticing was the first step of `lock-held`, so it ran only once someone
already suspected a problem.

The repair had a gap as well. For a failed ordinary check, `lock-held`
said to fix it on its own branch and stopped there. Re-running the failed
job tests the old merge ref, without the fix. #391 needed
`gh pr update-branch --rebase`, which no skill named.

## Decision

Noticing and repairing are separate concerns.

1. **Noticing is a policy, enforced by a hook.** At session start, a
   script checks the remote state and prints one line per finding: what
   is held, why, and the command to look at it. It prints nothing when
   all is well, and always lets the session start, GitHub unreachable
   included. It joins the SessionStart hook of ADR 0040, decision 7. For
   Codex, `AGENTS.md` says to run the same script at the start of a
   session: Codex 0.177.4 runs a SessionStart hook, but its output, plain
   or JSON, did not reach the model in `codex exec` (measured
   2026-12-20).
2. **It reports; the owner decides.** A finding goes into the session's
   first reply, and the session goes on with the owner's request.
   Vulnerabilities still come first and still block (`vuln-triage`).
   An agent no longer starts the repair on its own: "fixing a gate that a
   `flake.lock` update broke" and "finding why the lock chain stopped"
   leave the list in `AGENTS.md` of work started without being asked
   (#255), and wait for the owner, like the rest of `lock-held`.
3. **Scope.** The lock chain across hypatia-tile/emacs-flake,
   hypatia-tile/nix-packages and this repository: a held lock PR and a
   failed update run. And failed CI on `main` in this repository. The
   script reads that state itself, not the `lock-chain` issue: its notices
   restate the same state and stay after it is resolved. Open PRs waiting
   on the owner are left out: `session-close` checks them.
4. **Repairing is a procedure.** `lock-held` keeps only the repair. For a
   failed ordinary check, the standard repair is to fix it locally on its
   own branch and merge that through its own PR, then close the held lock
   PR with `--delete-branch` and start the update again with
   `gh workflow run`. The fresh PR is tested against a `main` that has the
   fix. The other cases (a capacity re-run, an Emacs cache miss, a
   vulnerability deferral, and explaining a closure-diff hold before an
   `--admin` merge) are unchanged. A failure on `main` takes the first
   half: a fix on its own branch.

This settles ADR 0040's *TBD* on where a failing check notifies the owner:
the session-start report, beside the `lock-chain` issue's notices.

## Consequences

- A held lock or a broken `main` is known at the start of the next
  session, whatever that session is for.
- Every session start makes a few GitHub queries across three
  repositories, which adds seconds and needs the network. A failed query
  is reported as "could not check", not as "all is well".
- A session that starts while something is held carries the finding in its
  first reply even when the owner's request is unrelated. That is the
  point, and it is one line.
- Closing and restarting a held lock PR fetches the newest inputs again,
  not the set the closed PR tested, so the fresh PR may carry a few more
  updates. Its predecessor's findings stay on the closed PR.
- Codex depends on following the `AGENTS.md` line; only Claude Code gets
  the check mechanically.
