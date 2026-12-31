# AGENTS.md

Rules for any coding agent working in this repository. This file is the
source of truth for them (ADR 0019); `CLAUDE.md` and any future
tool-specific file (`GEMINI.md`, …) point here and add only what is specific
to that tool. Adding an agent must not fork the rules.

Start from `docs/README.md`: it is the index of every document and skill, and
it marks which documents describe the current system and which are records of
the 2026-07 migration.

## What this repository is

The macOS configuration for one Mac, the host in `hosts/`, as a single Nix flake:
nix-darwin for the system layer, Home Manager (as a nix-darwin module) for
everything user-facing. It has been the live single source of truth since the
2026-07-14 cutover (ADR 0015, finalized by ADR 0018).

What is installed, and at which version, is not declared here: Nix packages,
Homebrew casks and brews, fonts, `nixpkgs` and the overlays live in
[hypatia-tile/nix-packages](https://github.com/hypatia-tile/nix-packages),
which this flake imports as an input (ADR 0037). This repository configures
the tools; a tool that needs both is added there first and removed here first.
From a session here, nix-packages is changed only through Claude Code's
`nix-packages` sub-agent; any other agent works on it from a session in that
checkout (ADR 0038).

## Hard rules

- **Never run `darwin-rebuild switch`, any activation script, or `sudo`.**
  Your work is build-only — `nix flake check`, `darwin-rebuild build`, closure
  diff. Applying is the owner's manual step (ADR 0003, ADR 0015). A merged
  change is not an applied change, and saying otherwise is a reporting error.
- **Commit on a feature branch without asking; never push** (ADR 0036). The
  owner pushes and merges. Every commit runs the Git hooks, and the next
  report names the branch, each new commit's short hash and subject, and
  that nothing has been pushed. A commit left out of the report is a
  reporting error.
- **The legacy repositories are read-only.** `~/github/dotfiles` and
  `~/github/nix-darwin` are archived rollback material (ADR 0010, ADR 0018)
  and must never be modified. Do not run their `bin/dot-link.sh`.
- **No secrets in this repository**, ever (ADR 0009). Record a secret-bearing
  path by filename only; never read its contents.
- **All repository artifacts are in English** — documents, code, comments,
  commit messages, PR bodies. Conversation with the owner may be in Japanese.

These rules are enforced for every agent by `bin/agent-guard.sh`, a
pre-tool-use hook registered for Claude Code and Codex (ADR 0027). A refusal
that names `agent-guard` is a rule taking effect, not an obstacle: hand the
step to the owner, and never rephrase the command to get past it. If the guard
refuses something the rules allow, that is a bug in the guard — say so and
stop, rather than working around it.

## How work is organised

- **Procedures live in skills, not in documents** (ADR 0019). They are written
  as `.claude/skills/<name>/SKILL.md` and mirrored into `.codex/skills/<name>`
  by a relative symlink, because Codex reads a repository's skills from
  `.codex/skills` and `.agents/skills` and never from `.claude/skills`
  (measured on codex-cli 0.154.0). Claude Code and Codex both load them
  automatically; any other agent should read the file directly. A new skill
  needs that link — `bin/check-skills.sh` fails without it. Documents index and
  explain; they do not restate steps. If you find yourself copying a procedure
  into a document, that is the mistake this rule exists to prevent.
- **User-scope agent skills live in `config/agents/skills/<name>/`** (ADR
  0028) — the owner's skills for every repository, linked into
  `~/.claude/skills` and `~/.codex/skills` by Home Manager (ADR 0034) from
  `modules/home/payloads/shared.nix`. Add one through
  `config-change`. Whenever you touch one:
  - **An edit is live at once, in every agent session on this machine** —
    before it is committed, in unrelated projects, and it follows the branch
    checked out here. Never leave a skill half-finished.
  - **Decide the scope first.** A skill belongs here only if it still makes
    sense in a repository you have never seen; one that names this
    repository's layout, ADRs or CI belongs in `.claude/skills/`.
  - **A skill copied from elsewhere gets an entry in
    `config/agents/skills/NOTICE.md`** — source, copyright holder, licence,
    date — before it is committed.
  - **No secrets, internal hostnames or personal paths** beyond
    `$HOME`-relative ones: every agent reads these in every repository.
- **Report the remote state at the start of a session** (ADR 0042). Claude
  Code gets it from a SessionStart hook; any other agent runs
  `bin/remote-state-check.sh` itself before the owner's request. Each line it
  prints goes into the first reply, and then the owner's request goes on;
  `lock-held` repairs a finding when the owner asks.
- **Run `preflight` before proposing a PR.** It mirrors every required CI gate
  locally. Skipping it has round-tripped PRs through CI on trivial format
  failures.
- **Git hooks run the gates on commit and push** (ADR 0032), once
  `core.hooksPath` is set (`manual-setup`). Since a commit needs no approval
  (ADR 0036), the hooks are its only check: run `bin/hooks-health.sh` before
  the first commit of a session, and if it fails, report it instead of
  committing. A commit or push a hook refuses is
  a finding to report, never one to get past. `agent-guard` refuses the
  bypasses (`--no-verify`, `core.hooksPath`, Lefthook's skip variables, and
  writes to the hooks or to an untracked `lefthook-local.*`). If the
  refusal is `cannot connect to socket at '/nix/var/nix/daemon-socket/socket'`,
  the cause is your sandbox, not the change. Ask the owner to run that commit
  outside the sandbox (#196).
- Work on short-lived feature branches off `main`, with Conventional Commits.
  One concern per branch. The `pre-commit` hook refuses a commit on `main`
  (`bin/check-branch.sh`).
- **ADRs** live in `docs/adr/NNNN-slug.md` (MADR-lite), always start as
  `Status: Proposed`, and start from an issue they cite (ADR 0035); only the
  owner promotes one to Accepted. Existing ADRs are never edited — a changed
  decision gets a new ADR that supersedes the old one. Use the `adr-new`
  skill.
- **`flake.lock` moves only in dedicated commits** (ADR 0011), which
  `bin/check-lock.sh` enforces at commit time and in CI. The update
  workflow opens the lock PRs, and they merge themselves once every
  required check passes (ADR 0040); the switch stays the owner's. Build and check
  invocations pass `--no-update-lock-file` so they never mutate the lock as a
  side effect; ad-hoc `nix flake update` is denied in tooling.
- **Deferred work lives in GitHub Issues**, not as TODOs in documents
  (ADR 0019). Before starting a change, check `gh issue list` — the reason
  something was postponed is usually already written down. An idea that is
  not an issue yet is one comment on the open inbox issue, and the roadmap
  issue orders issues only (ADR 0035); the `inbox` skill handles both.

- **Some work is started without being asked** (#255). When an agent comes
  across one of these, it does the work on its own branch, commits it, and
  reports it as it would any commit (ADR 0036). It still never pushes:
  - fixing an `agent-guard` refusal of something the rules allow, never a
    change that lets through more than the rules allow;
  - recording a gap it finds as an inbox entry (`inbox`);
  - naming the check after a switch (`lock-held`).

  A held lock PR, a failed update run and a failing `main` are reported, not
  repaired: the repair, `lock-held`, starts when the owner asks (ADR 0042).

  The outcome of an inbox entry at triage is not on this list; it stays the
  owner's. An issue is taken up when the owner asks (`take-issue`).

- **A change the owner made is reviewed, not finished** (ADR 0043). The
  owner works by hand to keep their understanding of the system. When they
  ask for a review, an agent gives findings and runs the mechanical
  checks, and the owner makes every fix. It never edits or commits on the
  owner's branch unless asked for that specific fix, and the list above
  does not apply there. The procedure is `owner-review`.

## Working notes

Lessons that cost something to learn and are not tied to one procedure.
ADR 0019 moved procedures out of this file; working practices like these stay
here by the owner's decision of 2026-08-24, so this section is not a leftover
of that ADR.

- **Verify empirically; do not conclude from inference.** Confirm a claim
  about the running system with a real query before stating it. Do not declare
  a tool "not running" or a layer "fine" from a single check — and remember
  macOS process names are case-sensitive, so `pgrep -x aerospace` is a false
  negative for the `AeroSpace` binary. Chase asymmetries (one chord works,
  its neighbour does not) to a concrete cause.
- **Check the tail of files you write.** The file-writing tool occasionally
  appends a stray closing tag (e.g. `</content>`) to a file it creates, which
  then breaks Nix evaluation or lint. `bin/check-stray-tags.sh` catches it,
  and CI and `preflight` run it.
- **A matching store path proves nothing about comments.** When files are
  copied or moved between repositories, compare them as text too. Stage 2
  of #310 met its bar, the same store path as before, while
  nix-packages' `shared.nix` still had a comment that #315 had corrected
  here after the copy was taken; hypatia-tile/nix-packages#13 found it.
  The same goes for what is not a file: the copy took no repository
  settings (hypatia-tile/nix-packages#16).
