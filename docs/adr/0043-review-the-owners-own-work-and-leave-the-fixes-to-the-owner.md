# 0043. Review the owner's own work, and leave the fixes to the owner

- Status: Proposed
- Date: 2026-12-31

## Context

Almost every change in this repository is written by a coding agent, and
the owner reads the result: a diff, a report, a PR. The owner's
understanding of the codebase, the documents and the running system
shrinks as a result, because reading a finished change builds much less of
it than making one (#407).

The owner wants to do part of the work by hand again, and have an agent
review it: for example editing a document, writing a configuration change
and observing the behaviour before and after it, or proposing a change by
changing the code. These are examples, not a complete list.

Nothing stops the owner from working by hand. The rules in `AGENTS.md`
bind agents, ADR 0022 lets the owner switch from a branch to try a change,
and the Git hooks check the owner's commits as they check an agent's. What
is missing is the agent's side. No procedure says how an agent reviews the
owner's work, and the rules push the other way: an agent commits without
asking (ADR 0036) and starts some work unasked (#255), so it tends to
finish the work instead of leaving it to the owner.

## Decision

1. **The owner's change is reviewed, not finished.** When the owner has
   made a change and asks for a review, the agent gives findings only:
   what is wrong, where, why it matters, and, where there is more than one
   way to fix it, what each one leads to. The owner makes the fixes and
   asks again. The agent changes the owner's work only when the owner asks
   for that specific fix. It never commits to the owner's branch, and the
   list of work started without being asked does not apply to it.
2. **The owner observes; the agent adds the mechanical checks.** Where a
   change needs evidence beyond its diff, the owner does the observing and
   the interpreting: behaviour, output, how a document reads against the
   system. The agent first says what to look at and what result would
   confirm the change, including what to record before a switch, and asks
   what the owner expects. It adds only the checks a person cannot easily
   do by eye (the hooks and `preflight`, the closure diff,
   `bin/running-main-check.sh`, store paths, versions), reported as plain
   data.
3. **It applies when the owner asks.** Otherwise an agent still writes
   what the owner asks it to write. To keep the balance visible,
   `session-close` names which changes of the session the owner wrote and
   which the agent wrote.
4. **The review is pinned to a commit and given in the conversation.** It
   names the commit it read, so both sides know which version a finding
   is about.

The procedure is the `owner-review` skill.

## Consequences

- The owner's changes take longer: each finding goes back to the owner,
  and a fix goes through another review.
- An agent holds back on work it could finish, by rule rather than by
  judgement, while it reviews the owner's work.
- Whether the owner's share of the work grows is visible at each
  `session-close`, but nothing enforces it. If it keeps shrinking, a later
  decision can make owner-written work the default for some kinds of
  change.
- Review feedback lives in the conversation, so it is not kept unless the
  owner records something from it, through `session-close` or an issue.
