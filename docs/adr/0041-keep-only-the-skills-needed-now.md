# 0041. Keep only the skills needed now, and prune them in small steps

- Status: Proposed
- Date: 2026-12-17

## Context

Procedures live in skills (ADR 0019), and the owner's skills for every
repository live in `config/agents/skills/` (ADR 0028). Skills are added and
extended when a session needs them, but nothing ever asks whether one is
still needed, so they only grow. On 2026-12-17 there were 23 skills, 2,276
lines in all, and eight of them had not been invoked from any repository in
the month of transcripts this machine keeps (#386).

## Decision

1. **Scope.** This applies to the repository's skills in `.claude/skills/`
   and to the user-scope skills in `config/agents/skills/`.
2. **A skill stays only while a concrete near-term use can be named.**
   Usage data is evidence, not the rule: a skill for a rare event is not
   kept just in case. Deleting is cheap to reverse, since git history keeps
   the skill, and it comes back, updated, when the need does. The owner
   decides each deletion.
3. **A sentence stays only if it changes what the agent does.** History and
   rationale belong in the ADR the skill cites; what `AGENTS.md` says, or
   what the agent would do anyway, is not repeated. There is no line limit.
   In a skill that is a list of independent entries, such as
   `manual-setup`, rule 2 applies to each entry.
4. **Two moments apply the rules**, both in `session-close`:
   - its retrospective looks at the skills used in the session;
   - once a month, it starts a sweep of the skills not used since the last
     one, across all repositories, recorded in one issue per sweep, titled
     `Skill sweep YYYY-MM`. The issue records the outcome for each skill
     reviewed, kept ones included, with the reason.

   A user-scope skill used in another repository is reviewed by the sweep;
   there is no step for it in other repositories.

## Consequences

- Skills shrink in small steps instead of in a large clean-up, and each
  change is small enough to review.
- A deleted `manual-setup` entry leaves nothing that reminds a new Mac of
  its step. Rule 2 accepts that; deleting such an entry is the owner's call.
- Transcripts are kept for about 30 days, so a monthly sweep sees the usage
  since the previous one, and no more.
- A problem in a user-scope skill seen in another repository can wait up to
  a month, unless the owner asks for an issue through `host-environment`.
