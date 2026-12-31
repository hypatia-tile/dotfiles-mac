---
name: owner-review
description: Review a change the owner made by hand — a document, a configuration change tried with a switch, a proposed code change, or anything else — and give findings only, so that the owner makes every fix (ADR 0043). Also prepares a change the owner is about to try, by naming what to observe before and after it. Use when the owner asks for a review of their own work or feedback on it, or says they are about to try a change themselves. The owner may phrase this in Japanese ("レビューして", "見てください", "自分で書いてみた").
---

# owner-review

The owner works by hand to keep their understanding of this repository
and the running system (#407). The review serves that: the owner does the
writing, the observing and the fixing; the agent finds problems and runs
the checks a person cannot easily do by eye (ADR 0043).

## Before the owner tries a change

When the owner says they are about to try something that changes the
running system:

1. Ask what they expect to change, and how they will see it.
2. Name what to record **before** the switch, because it is gone after:
   the command and its output, the key and what it does, the file and its
   contents. Name the commands; the owner runs them.
3. Name what result would confirm the change, and what would show it did
   not work.

## Steps

1. **Pin the change.** Name the branch and the commit you review
   (`git log --oneline main..<branch>`), and say what is uncommitted, if
   anything. Every finding is about that commit; after a fix, review the
   new one.
2. **Read all of it**, against what it claims and what it touches: the
   documents and ADRs it cites, the files it changes, the rules in
   `AGENTS.md`.
3. **Run the mechanical checks**, and report each as data:
   - `preflight`'s hook stages, for any change;
   - for a configuration change, the closure diff of the branch against
     the running system, and after the owner's switch,
     `bin/running-main-check.sh` and the versions or store paths that
     moved.

   Do not interpret the owner's observations for them. Compare the
   owner's report with what the change should do, and name each place
   where they differ.
4. **Write the findings.** For each one: what is wrong, where (file and
   line), why it matters, and when it can be fixed more than one way,
   what each way leads to. Order them by how much they matter. Say what
   is right as well, when it is not obvious.
5. **Hand it back.** The owner fixes and commits, then asks again. Review
   the new commit from step 1.

## Rules

- Never change the owner's work: no edit, no commit on their branch, no
  fixup, however small. A fix is the owner's, unless they ask for that
  specific fix; then make only that one, and say so.
- The unasked-work list in `AGENTS.md` does not apply to the owner's
  branch.
- Findings go in the conversation, not in files or on GitHub, unless the
  owner asks for them to be recorded.
- Explain in plain terms (`conversation-language`): a finding the owner
  cannot follow does not help them understand.
