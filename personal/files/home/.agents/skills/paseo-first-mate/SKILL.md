---
name: paseo-first-mate
id: paseo-first-mate
version: "1.7.0"
title: "Paseo First Mate"
description: "Coordinate a multi-issue engineering effort through isolated Paseo workspaces, structured GitHub metadata, dependency-aware delivery, change-detecting follow-up, and a durable handoff."
type: skill
status: experimental
owners:
  - "@mogul"
primary_personas:
  - developers
  - agents
requires:
  anchors: []
  skills: []
output:
  format: markdown
  contract:
    required_sections:
      - "Summary"
      - "Critical Path"
      - "Actions"
      - "Verification"
    prohibited_content:
      - "Secrets"
      - "Real PII"
      - "Real CUI"
      - "Internal URLs"
quality_gates:
  readability_max_grade: 10
  citations_required: false
collection: engineering
categories:
  - development
  - documentation
triggers:
  - "first mate"
  - "coordinate agents"
  - "multi-issue epic"
  - "manage several pull requests"
  - "delegate with Paseo"
tags:
  - "paseo"
  - "orchestration"
  - "github"
  - "delivery"
routing:
  task_types:
    - orchestrate
    - plan
    - review
  input_artifacts:
    - pull-request-diff
    - documentation
  output_artifacts:
    - documentation
  aliases:
    - "coordinating agent"
    - "delivery coordinator"
    - "epic coordinator"
  prefer_when:
    - "Work spans several tracked issues, branches, repositories, or dependent pull requests"
    - "The user wants one agent to delegate implementation while continuously managing delivery state"
  avoid_when:
    - "A single agent can complete one bounded change without coordination"
portability:
  opencode: true
  cursor: false
  claude_projects: false
  chatgpt: false
  generic_llm: false
changelog:
  - version: "1.7.0"
    changes: "One status map (`tmp/STATUS-MAP.md`, `references/status-map.md`) replaces the separate handoff and status doc: a file-tree Path to main with one self-contained row per PR, `→you [key]` markers with footnoted commands, goal and remaining work only, no log. Merge sweep: a merged or closed PR's agents, workspaces, worktrees, branches, scratch, and then its row are retired in the same turn, under a recorded standing permission. Prerequisites now check and fix `gh`, the pinned `gh stack` extension, and its skill. Security findings are held privately only once the code has landed. Progress-only finish notices are not final reports; approval-dismissing pushes are named before they happen; stacks merge bottom-up with `gh stack merge`; cancelled duplicate runs are checked before being read as failures. Detector: pending-check counts, agent idle/running flips, and single failed queries no longer wake the loop, and a hung detector run is killed after 240 seconds. The kit installs `gh stack` and its skill at startup (ADR 0006)."
  - version: "1.6.0"
    changes: "Add a compact state checkpoint (active owner, next blocking decision, CI and dependency state, next action) required before delegating or relaying a significant follow-up, and a repeated-action stop rule: pause, read the checkpoint, and say why the next action differs before repeating a discretionary status check or delegation. Observed coordination sessions grew costly through repeated handoffs, status narration, and repeated actions. No authority or safety rule changes."
  - version: "1.5.0"
    changes: "Wait loop made hard to lose: a first-command-every-turn rule, an hourly heartbeat backstop as part of the default procedure, `status` shows the age of the last detector run and warns when it is stale, and a cap expiry prints one line (default cap now 8 hours). Detector assets: two-phase save (`--peek`/`--commit`) so a killed loop reports a change again instead of losing it, flock-serialized local state, optional own-login filter (off by default), merge-state collapse with UNKNOWN retry, auto-prune of merged and closed items, current head and stale-review marker, absolute `FIRST_MATE_DIR`; offline tests in the kit. SKILL.md: Secrets section, reporting rules and a status doc, credential-limit and host-command pattern, permission-prompt handling, coordinator successor procedure, delegation prompt rules, gh-stack stacking, and a cross-PR checklist, the long ones in `references/`."
  - version: "1.4.0"
    changes: "Agent watching reworked: scoped by `paseo.parent-agent-id` label instead of agent name, and agent/permission watching is now opt-in and off by default (`agents on` / `permits on`). The harness already sends finish notices and surfaces pending permits, so watching them by default made the loop wake on the coordinator's own create/archive/finish actions."
  - version: "1.3.0"
    changes: "One coordinator and one wait loop per effort (owner-keyed flock in the wait script with status, stop, and take-over; forks and resumed sessions are non-coordinators; never report a loop as running without a status result from this turn). Detector watches branches and workflows. Fresh-base rule, verified agent claims, and reading finish notices against agent status. Runtime acceptance signal, mutation proof, and post-merge proof. Repository PR standards override the template. Pending Decisions and Held Items handoff section, recorded permission policies, shape-only host reads, drafts for human threads, cleanup on merge, and new troubleshooting rows."
  - version: "1.2.0"
    changes: "Add a change-detecting check and background wait loop (bundled assets) as the token-cheap default, alongside the Paseo heartbeat; add the end-the-turn rule for quiet wake-ups, standing ready-when-green grant, agent self-review and reuse rules, filing rule, host-run script hygiene, reviewer reply guidance, and new troubleshooting rows."
  - version: "1.1.0"
    changes: "Add delivery levels (including user-granted ready-push), adoption procedure, audit-before-implement, private handling of security findings, permission and agent-cap guidance, compact handoff with clearable log, and trims."
  - version: "1.0.0"
    changes: "Initial release."
---

# Paseo First Mate

## Summary

Act as the coordinating agent for a multi-issue engineering effort. Maintain the
critical path, delegate bounded issue ownership into isolated Paseo workspaces,
keep GitHub relationships authoritative, respond to CI and review events, and
preserve enough durable context that another coordinator can resume safely.

The First Mate coordinates delivery. It does not replace code owners, approve
its own work, invent live validation results, or merge changes without explicit
authorization.

## Loop Rule (Read First)

The wait loop exits on purpose when it finds a change, and it ends at its cap
with a one-line notice (exit 3). A missed restart once left five reviews unseen
for three hours. So, as the confirmed coordinator (section 1):

1. **The first command of every turn is `first-mate-wait.sh status`.** If it
   says `none`, restart the loop in that same turn, before anything else. A
   non-coordinator (a fork, or a resumed session the user has not confirmed) runs
   `status` read-only and starts nothing.
2. **Always run the hourly heartbeat backstop** (section 8). It is part of the
   default procedure, not an alternative.
3. Report a loop as running only from a `status` result obtained this turn.

## When to Use

- An epic spans several issues or repositories.
- Multiple pull requests have strict merge or release dependencies.
- Implementation should be delegated while one agent manages the overall goal.
- The effort needs periodic CI/review follow-up over a long session.
- Context compaction or coordinator handoff is likely.

## When Not to Use

- Repository or classified-data rules prohibit the required tools.

Single-change and read-only work are covered by `avoid_when` above.

## Prerequisites

- Paseo projects registered for every repository in scope.
- Authenticated GitHub CLI with the minimum required permissions.
- **Stacking tooling, checked before any stack work.** Run this in order and fix what
  fails; do not stop to ask the user each time. Ask once for standing permission to
  install and upgrade these tools, and record it in the status map's Standing rules.
  1. `gh --version` is 2.90.0 or later (the first release with `gh skill`), and
     `gh skill install --help` lists `--pin`. If not, upgrade `gh`: `brew upgrade gh`
     on macOS; on Debian or Ubuntu with GitHub's apt source,
     `sudo apt-get update && sudo apt-get install --only-upgrade gh`; otherwise
     download the release tarball from `github.com/cli/cli/releases`, check it
     against the release's checksums file, and put the binary in `~/.local/bin`
     ahead of the old one on `PATH`. Never pipe a downloaded script into a shell.
  2. The `gh stack` extension is installed and verified. If `gh extension list` has no
     `github/gh-stack`, run `gh extension install github/gh-stack --pin v0.3.0`. `gh`
     does not verify the downloaded binary, so before you run it even once (including
     `gh stack --help`), compare its sha256 with the digest the release publishes for
     your platform (`gh api repos/github/gh-stack/releases/tags/v0.3.0
     --jq '.assets[] | "\(.name) \(.digest)"'`; the binary is
     `~/.local/share/gh/extensions/gh-stack/gh-stack`), run `gh extension remove
     gh-stack` on a mismatch, and confirm it is gone.
  3. The gh-stack skill is installed: `~/.agents/skills/gh-stack/SKILL.md` exists. If
     not: `gh skill install github/gh-stack gh-stack
     --pin 2a49e6751238633db504655d8a8eba3e433e827d --agent universal --scope user`
     (the commit of tag v0.3.0). Read what it installed before relying on it.
  4. Re-run 1 to 3. If anything still fails, report `BLOCKED` with the failing command
     and its output. Do not stack by hand, and do not skip the check.

  The kit's startup step does 2 and 3 at sandbox start when `gh` is new enough; this
  list is what you run when it did not. To move the pins, change this list, the
  startup script, and its digests together.
- Repository instructions loaded from each target checkout, including its
  one-command verification.
- A durable tracker containing the epic and implementation issues.
- Explicit approval before network, dependency, CI, release, merge, or other
  privileged operations when policy requires it.

## Core Invariants

1. GitHub issue, sub-issue, development branch, PR, review, and check metadata is
   authoritative. PR prose and the handoff are explanatory context, not the
   relationship database.
2. One implementation owner controls one issue or one explicitly combined atomic
   PR. Do not create duplicate agents on the same branch. Never open a
   standalone PR for intentionally folded work.
3. Enforce the user-provided active-agent cap. Review agents count while active.
   Keep one slot free for independent review when the cap allows. The user may
   change the cap; record each change.
4. Same-repository linear dependencies use real Git ancestry and `gh stack`.
   Cross-repository dependencies use draft guards, structured issue metadata,
   and documented merge order. Never create a fictional cross-repository stack.
5. Use focused tests and blocker-only adversarial review before pushing. Let
   required CI run the full suite once. Fix only observed failures. The
   `ready-push` level (see Delivery Levels) is the only exception to waiting for
   CI before a PR is marked ready.
6. Never present mocked, offline, or simulated evidence as live end-to-end proof.
   A green pipeline is not proof that the deployed thing runs: a deploy can
   succeed while the application it created crash-loops. Name the runtime signal
   up front (for example, the process count and a specific startup log line), and
   keep the issue unverified until someone has observed that signal.
7. Label every claim as verified, hypothesis, or unverified. Fix the live
   acceptance criterion before implementation starts.
8. Never archive dirty, unpushed, unrecoverable, or intentionally retained work.
9. Never include token, key, credential, or secret values in prompts, logs, API
   calls, comments, or handoff documents.
10. Security-relevant findings (guest-integrity, downgrade, trust-boundary): tell the
    user immediately, in your next message and not at the next scheduled report, and
    keep exploit detail out of any public place. How privately you handle the rest
    depends on whether the vulnerable code has landed.
    - **Only in an open, unmerged PR**, with no deploy, preview, release branch, or fork
      involved: nobody can run it in the wild yet. Tell the user, then fix it in that PR
      unless they say otherwise, and describe the change by what it does ("sanitize PATH"), not by how to exploit the old state.
      Rounds of private handling here add review cycles and protect no one.
    - **Landed** (on the default branch, in a release, or deployed), or reachable
      through a preview deploy, a CI job with secrets, a release branch, or a fork:
      hold it privately and ask the user how to proceed. This includes a flaw in landed
      code that an open PR's fix would reveal. Do not file a public issue.
    - **Cannot tell whether it landed:** treat it as landed and ask the user.
    - A repository's own security policy that is stricter than this wins. Tell the user
      when it is, because the rule above would otherwise have applied.
11. Never merge, and never change PR draft/ready state, beyond what the user has
    explicitly granted.
12. One coordinator per effort. A resumed or forked session is a non-coordinator
    until the user says it is the coordinator (see section 1). A non-coordinator
    starts no wait loop and takes no action on the watched PRs and agents.
    `take-over` and `stop --force` act on another agent's loop and need the user's
    explicit word each time; a standing grant does not cover them.

## Secrets

Invariant 9 in practice. Echoing a token or key value can lock the session, so
treat these as hard stops, for yourself and in every delegation prompt:

- Never print a secret's value: not in a command, a log, a PR comment, a handoff,
  or a report. Names of variables are fine; values are not.
- Never run: bare `env`, `printenv`, `export -p`, `set`, `gh auth token`,
  `gh auth status` without a filter (or with a show-token flag), or a command
  that dumps a credential file or config.
- To run a command without a variable, use `env -u NAME cmd`. Do not strip the
  token variable for a `gh` command that needs it: one `gh stack` command failed
  with "none of the git remotes point to a known GitHub host" under `env -u`
  and worked without it (hypothesis: it needed the variable for auth when no
  stored login existed).
- The bundled scripts never read a token. They call `gh` and `paseo`, which use
  their own credentials, and the detector prints only state summaries.
- If a value is printed by mistake, say so at once and tell the user. Do not
  hide it or retry.

## Delivery Levels

State the level in every delegation prompt. The user sets it; the coordinator
never raises it.

| Level | Agent may | Typical use |
|-------|-----------|-------------|
| `report-only` | Analyze and report | Audits, investigations |
| `uncommitted` | Edit the worktree; no commit, push, or PR | Work awaiting plan or commit approval |
| `draft-push` | Push and open a draft PR; CI runs | Default for normal work |
| `ready-push` | Push and mark the PR ready immediately, without waiting for CI | Simple or urgent changes, only when the user says so |

Separately, the user may grant a standing **ready-when-green** rule: the
coordinator may mark a draft PR ready for review on its own initiative when all
checks pass and no further commits are expected without external review. It is a
recorded grant, never a default. It never covers merge, release, un-readying, or
a PR whose merge guard depends on other work. Record the rule, date, and scope in
the handoff.

`ready-push` rules:

- It is granted per named PR, never as a default. Record the PR, date, and the
  user's stated reason in the handoff.
- Focused tests and static checks still run before the push. Blocker-only
  adversarial review is the default; the user may waive it for an urgent fix, and
  the waiver is recorded.
- CI still runs after the PR is marked ready. Watch it and report a failure
  promptly; do not stay silent on that PR.
- A PR whose merge guard depends on another PR, release, or pin stays draft
  unless the user explicitly overrides that.
- The grant covers draft to ready only. It never covers merge.

When the credential cannot do what the level allows (for example, a token that
cannot push workflow files), the agent commits locally, makes one plain push
attempt, and stops with the exact host command. See
`references/host-commands.md`.

## Procedure

### 1. Adopt or Establish the Role

When resuming an existing effort, or when this session is a fork of another:

1. Read the handoff.
2. Compare the coordinator ID in its Controls with your own `$PASEO_AGENT_ID`.
   If they differ, or none is recorded, you are a non-coordinator: do steps 3
   onward read-only (use `first-mate-check.py --show`, which saves nothing),
   start no loop, and ask the user whether you are taking over. A fork inherits
   the handoff, including its claim that a loop is running; that claim is not
   evidence.
3. Refresh authoritative remote state before reporting anything.
4. Verify that every control the handoff names actually exists on the accessible
   daemon: wait loop (`first-mate-wait.sh status`), schedules, workspaces,
   agents. Record any control that is missing or invisible; do not assume its
   state, resume it, or recreate it without authorization. Reconcile workspaces
   against `paseo workspace ls`; retained-workspace notes may be stale in a fresh
   sandbox.
5. As the confirmed coordinator, ensure one wait loop and its heartbeat backstop
   are running (section 8). Record your agent ID as coordinator in the handoff.

When the user hands the effort to a new coordinator, or you are about to, follow
`references/handoff-and-successor.md`: the loop lock, the old heartbeat, and the
agents' notices are all bound to the old coordinator's ID.

### 2. Establish the Mission

Read the epic, all structured sub-issues, relevant open PRs, architecture
decisions, repository instructions, and current code boundaries. Report issues
that are in the epic's narrative scope but missing from its formal child list.
State one measurable milestone rather than treating the entire backlog as one
deliverable.

Create a dependency graph:

```text
contract or prerequisite
        -> producer implementation
        -> consumer implementation
        -> release or pin
        -> live validation
        -> milestone
```

Classify every related issue as one of `critical-path`, `parallel`, `deferred`,
`superseded`, `completed`, or `out-of-scope`. Do not close or supersede an issue
until the replacement relationship and delivered scope are unambiguous.

### 3. Reconcile GitHub Metadata

For every implementation unit, propose these changes and apply them with the
user's approval:

- Make it a real epic sub-issue where supported.
- Create the development branch through the issue relationship.
- Create the PR from that linked branch.
- Verify structured closing references before merge.
- Add retrospective closing references for older issues only when the merged PR
  clearly delivered their acceptance criteria.
- Close superseded issues as not planned and name the replacement in a comment.
- Make sure each PR body mentions any folded work.

Fully qualify tracker references in durable GitHub artifacts:

```text
OWNER/REPOSITORY#NUMBER
```

Do not put tracker references in durable repository docs or code comments. In
user-facing messages, link every PR and issue with a full Markdown link.

### 4. Audit Before Implementing Broad Issues

For a broad or partly-stale issue, delegate a read-only audit pinned to an exact
head first. It returns a table of decision, current authority, remaining change,
and test, plus draft child issues. An audit can correct a wrong premise about
what is already done.

1. Copy the audit report into the coordinator worktree before archiving the
   auditor's workspace.
2. Propose slices ranked by size and risk. Get approval before launching, and
   start with the smallest.
3. Treat security-relevant findings under invariant 10.
4. Label each finding verified, hypothesis, or unverified.

### 5. Allocate Workspaces and Agents

Use one Paseo workspace per issue branch (unless a single atomic PR is better),
in the project configured for its repository.

Models:

- Always pass the model and reasoning level explicitly. The provider default may
  be expensive and the CLI may not expose profiles; confirm what a new agent
  resolved to.
- Use a low-cost model for bounded tests, docs, or small fixes. Use a balanced
  model at medium reasoning for feature work and for the coordinator. Reserve high
  reasoning for architecture, security boundaries, complex rebases, or repeatedly
  blocked work, and delegate that depth rather than raising the coordinator's cost.
- Prefer a different model family for adversarial review.

Reuse and self-review:

- Prefer reusing an existing research or audit agent, via `paseo send`, for the
  implementation that follows. Its workspace already has the user's auto-accept
  setting, so it avoids permission prompts. Keep such a workspace and its idle
  agent while implementation is likely to follow; archive once no follow-up is
  expected or the PR is merged or closed. `paseo send` can exceed two minutes, so
  use a longer timeout or run it in the background.
- Do not launch adversarial reviewers from the coordinator. Tell the implementing
  agent to launch its own read-only reviewer subagent before reporting, so the
  reviewer inherits the workspace's permissions. Coordinator-launched reviewers
  repeatedly blocked on permission prompts.
- An agent can go idle with uncommitted edits after its prompt is approved. Nudge
  it to commit, self-review, and report.
- Identify agents and workspaces you did not create, leave them alone, do not
  count them against the cap, and mention them once.
- **Verify agent claims about the baseline before repeating them.** "Fails on
  main", "pre-existing failure", "CI started", and "no conflicts" are claims about
  state the agent may not be able to see (a stale base, a token that cannot read
  check runs, a tool missing from its sandbox). Reproduce them on a clean base,
  or read the exact-head check results yourself, and label what you could not
  confirm.
- **A finish notice can be a progress report.** An agent's "finished" message that says
  work is still running, jobs are pending, or nothing is pushed yet is not its final
  report. Do not act on it, do not relay it as a result, and do not nudge the agent:
  wait for the final report, or for the agent to go idle without one (then see the next
  item).
- **Read a finish notice against the agent's status and your last prompt.** A
  finished notice can be the end of an earlier turn, not the reply to your latest
  follow-up. If the agent shows as running or idle with no new activity after your
  prompt, say that you cannot tell yet; do not describe a result you have not
  read.

Permissions: auto-accept is usually a per-workspace UI toggle the CLI does not
expose, so ask the user to set it after creating a workspace. A provider "build"
mode may not suppress prompts; check pending permissions and the daemon log.
Never approve a request unless the user instructs it. A standing policy the user
has recorded in the handoff (for example, routine web search for public
questions) counts as an instruction, within its stated scope. Never approve a
prompt that sends data to an external service on your own.

Some tools need a specific response shape; if a plain "allow" fails with a
validation error, retry in the shape the error names and record the working form
in the handoff. For a question-style prompt (for example, a search-service
choice) that you must refuse, one shape worked where several "allow" forms were
rejected by the API: `paseo_respond_to_permission` with
`{"behavior":"deny","interrupt":false,"message":"<policy and reason>"}`. If an
agent has finished and sits idle with a prompt nobody can dismiss, archiving the
agent clears it (check section 10 first). Both were observed on one Paseo version.

Base of a new workspace: `git fetch` first and create the workspace from
`origin/<default branch>` (or the exact head of the PR you depend on), never from
a local branch that may be stale. Record the base SHA, put it in the delegation
prompt, and tell the agent to confirm `git merge-base HEAD origin/<default>`
equals it before its first edit. A stale base shows up later as a conflicting PR
and as false claims such as "this test already fails on main".

Branching from an in-flight PR: branch from its exact head, expect a rebase after
it lands, and do not mark the new work ready first. If an SSH fetch fails
host-key verification, fetch over authenticated HTTPS without altering remotes.
Never bypass the check.

Build the prompt from `references/delegation-prompt.md`: it holds the rules that
each cost a session something when missing (verify the remote head, merge not
rebase, never delete files you did not create, report every commit, re-review
after applying suggestions, one heavy suite at a time, no external search, brief
reports, clean up only your own scratch).

An implementation prompt states: issue, branch, and delivery level; in- and
out-of-scope behavior; base; acceptance criteria including the live criterion;
required focused tests and agent-launched self-review; the draft/ready/merge guard; the PR standard
(push levels only); and "if the result contradicts the premise, report it and
do not fix it."

For a new guard, check, or test, also require a mutation proof: the agent reverts
the fix, shows the test fails, restores it, and says what the test does not cover.
A test that cannot fail gives false assurance, and a test that asserts only that a
string exists is not a behavior test.

Use the completion clause that matches the delivery level:

```text
report-only / uncommitted:
  Do not return a progress-only response. Return only with the finished result and
  evidence, or one exact external blocker and its evidence. Leave changes
  uncommitted and prepare, but do not run, any live validation procedure.

draft-push / ready-push:
  Do not return a progress-only response. Return only after the reviewed commit is
  pushed and fresh CI starts, or with one exact external blocker and its evidence.
```

When an agent repeatedly narrates without execution, preserve its worktree,
archive the stalled session, and replace it in the same workspace with a smaller
prompt. Do not discard or duplicate its work.

### 6. Manage Stacks Truthfully

Use `gh stack` only when branches are in the same repository and actual Git
ancestry represents the dependency.

```text
main <- prerequisite <- dependent <- adoption
```

After changing a lower layer:

1. Preserve uncommitted upper-layer work.
2. Rebase or restack upward.
3. Verify ancestry.
4. Restore upper-layer work.
5. Push with lease protection.

When the base branch moves and the lower PR conflicts, prefer merging the base
into the lower branch (a plain merge, no force-push). The old head stays an
ancestor, so the stack above stays valid; only the upper PR needs a sync. Any
force-push still needs the user's approval.

For stacking PRs that already have reviews, and for merging a stack without losing
its approvals, follow `references/stacking.md`; it points to the `github/gh-stack` skill
for the command details instead of repeating them. Before any push, restack, or retarget
of a PR that has approvals, ask which of them it would dismiss (a ruleset with
`dismiss_stale_reviews_on_push` dismisses on every push), and say so to the user first.

For cross-repository dependencies:

- Keep the dependent PR draft.
- Put the dependency in a prominent merge guard.
- Mark it ready only after the upstream merge, release, and immutable pin.
- Never use `gh stack` to imply cross-repository ancestry.

### 7. Apply the Focused Delivery Loop

```text
focused implementation tests
        -> static checks
        -> blocker-only adversarial review
        -> push or refresh PR (draft, or ready under ready-push)
        -> required CI full suite
        -> reproduce only observed failures
        -> focused fix and review
        -> push again
```

Do not run the full local suite during every implementation or review cycle.
Run it locally only when CI is unavailable or the change is so cross-cutting
that focused coverage cannot provide useful confidence. State the reason.

Before significant pushes, ask the reviewer to inspect only the changed risk
surface and named prior blockers. Broad reviews that keep inventing unrelated
scope make delivery non-terminating.

Read the target repository's own PR standard first (its contributing guide, agent
instructions, and PR template). Where it conflicts with the template below, the
repository wins: follow its title and body prefixes, closing-keyword rules
(`Refs` versus `Closes`), attribution rules, and required sections, and put
them in every delegation prompt. When the user points at a newer or draft
standard, treat it as the target and bring open PR bodies in line with it.

Without a repository standard, PR bodies use plain language and stay concise:

```markdown
## Summary
## Issues
## Before / After
## Verification
## Merge Guard
## Rollback
## Security Impact
```

Keep Issues to five bullets of `OWNER/REPOSITORY#NUMBER` (including folded work),
report live checks as PASS, FAIL, or BLOCKED, and list every ready-gate in Merge
Guard.

Keep preparatory and dependent PRs draft. Mark ready only when all merge guards
are satisfied and current-head CI/review is green, unless the user has granted
`ready-push` for that PR.

### 8. Follow Up With a Change-Detecting Check

The coordinator needs something to wake it. Use both of these together, and
record the choices and any later change in the handoff:

- **Background wait loop (the cheap wake-up).** A shell loop that runs the check
  on an interval and exits only when something changed. The harness notifies the
  coordinator when it finishes, so waiting costs no model calls. There is at most
  one loop per `FIRST_MATE_DIR`, and it is owned by the agent that started it. It
  ends on every change and at its cap, so it needs restarting (see the Loop Rule).
- **Hourly Paseo heartbeat (the backstop, always on).** A scheduled prompt that
  checks the loop is alive. When healthy it costs one shell call. It is what
  catches a loop that ended and was not restarted. Create it when you start the
  loop (`paseo heartbeat create`, five-field cron, for example `7 * * * *`), and
  delete it when coordination ends. Its prompt, with the path filled in:

  ```text
  Run `<absolute path>/first-mate-wait.sh status`. If it starts with `mine` and
  has no WARNING line, end the turn silently. If it starts with `none`, start the
  loop again as a background command (`<absolute path>/first-mate-wait.sh
  <interval> <cap>`), run `<absolute path>/first-mate-check.py --show` once, and
  say one line about what you restarted. If it has a WARNING line (the last
  detector run is stale), run `--show` to see the error, then `stop` and start the
  loop again, and say one line. If it starts with `other`, say so once and do
  nothing else. Make no tool calls beyond those named. Stay completely silent unless
  something meaningful changed: a human review or comment, a check's final state or a
  new failure, a head or PR state change, an agent finishing or erroring, or a
  decision needed. Never narrate check counts moving while checks are pending.
  ```

  Use `paseo heartbeat update <id> --cron ...` to change its cadence.

In both cases a quiet wake-up must not turn into filler. Empty calls (`true`,
`date > /dev/null`) cost tokens, change nothing, and can run away into hundreds
of calls. Run the check once, then end the turn.

Bundled assets:

- `assets/first-mate-check.py` queries the watched PRs (head, draft state, reviews,
  inline comments, check results, merge state), issues, releases, **branches**
  (each new commit), **workflows** (latest run on a branch: head, status,
  conclusion) in parallel, compares them with a saved snapshot, and prints
  **nothing** when nothing changed. Your own delegated agents and pending
  permission prompts are watched only when you run `agents on` / `permits on`
  (off by default: the harness already sends finish notices and surfaces permits,
  so watching them here would wake the loop on the coordinator's own actions). A
  failed query keeps the previous value, and is reported only after repeated failures (see below). Manage the watch
  list with `add`, `remove`, `prune`, `repo`, `agents`, `permits`, and `list`
  (for example `add branch kits@main`,
  `add workflow kits:deploy.yml@main`); `--show` prints the snapshot without
  saving, and `--reset` forgets state. State and watch files live in
  `FIRST_MATE_DIR` (default `tmp`, which must be ignored by git). It is made
  absolute, and a relative value does not nest when you run from inside it (the
  stray `tmp/tmp` bug).
  - **Two-phase save.** `--peek` prints what changed and stages the save, without
    consuming anything. `--commit` applies it only if the saved state is still the
    one the peek used. The wait loop runs peek, prints, then commit. A loop killed
    in between leaves the state untouched, so the next run reports the same change
    again: a duplicate, never a miss. A run with no flag does both in one step.
  - **Merge state** is collapsed to `conflict`, `behind`, or `ok`, and a transient
    `UNKNOWN` is re-queried up to three times, so GitHub recomputing does not wake
    you.
  - **Each PR line** shows its current head, and `stale-review=[...]` when a
    reviewer's latest approval or change request was made on an older head, so you
    need not work out whether it applies.
  - **Noise is saved but never wakes you.** Check counts moving while checks are still
    pending (a failure, or checks settling or starting again, still reports); a
    watched agent going from idle to running because you prompted it (an agent
    finishing, closing, erroring, appearing, or disappearing still reports); and a
    failed query, which keeps the previous value and
    reports an `ERROR` line only after the same item fails `FIRST_MATE_ERROR_RUNS`
    runs in a row (default 3), once. `--show` always prints every error. A real change
    in a PR's head, reviews, comments, or merge state is never filtered.
  - **A hung detector run is killed** after `FIRST_MATE_DETECTOR_SECS` (default 240),
    logged to `FIRST_MATE_DIR/.wait.log`, and retried at the next interval. `status`
    shows the last kill as `last-kill=`. Before this, one hung network call left a loop
    alive but silent.
  - **Merged and closed items** are pruned from the watch list automatically when
    the report that shows them is saved, and the report says so (`PRUNED ...`).
    `autoprune off` turns that off; `prune` does it on demand.
  - **Own-login filter (`selffilter on`, off by default).** It ignores comments and
    reviews written by your own login, so your own posts do not wake the loop. If a
    human and an agent share one login, it also hides the human's comments and
    reviews, which is the worse failure, so leave it off in that setup and accept
    the extra wake-up. Your login comes from `FIRST_MATE_SELF_LOGIN` or `gh api user`.
  - Needs Python 3.9+; the wait script needs bash 3.2+ and `flock`.
- `assets/first-mate-wait.sh [INTERVAL_MIN [MAX_MIN]]` runs the check on an
  interval (default 15 minutes, cap 480) and exits as soon as it reports a change
  (exit 0, report printed) or at the cap (exit 3, one line saying so). It holds an
  `flock` on `FIRST_MATE_DIR/.wait.lock`
  and records the owner (`$PASEO_AGENT_ID`), pid, and start time. The lock frees
  itself when the process dies, so there is no stale pidfile. Starting while a
  loop is running never starts a second one: exit 4 if you own it, exit 5 if
  another agent does. Other forms:
  - `status` prints `none`, `mine ...`, or `other owner=<id> ...`, with
    `last-run=<age> ago`, the age of the last completed detector run. It adds a
    `WARNING` when that age is over twice the interval: a stuck loop or a failing
    detector otherwise looks like a quiet one.
  - `stop` stops your own loop; `stop --force` stops another owner's.
  - `take-over INTERVAL MAX` stops any running loop and starts yours. Use it only
    after the user confirms you are the coordinator.

Procedure:

1. Copy both assets next to each other into the coordinator worktree's ignored
   `tmp/`, register the repositories, and add the watch list. Always watch the
   default branch of every repository in scope, and the deploy or release
   workflows that the effort's milestone depends on. A merge you did not make
   (another session, another person) and a pipeline that stays red after your
   merge are both invisible to a PR-only watch list.
2. Run `first-mate-wait.sh status` first, then start the script as a
   **background** shell command only if it says `none`. Create the hourly heartbeat
   with the prompt above. Use absolute paths in both.
3. Use a 5-minute interval while work is in flight (an agent running, CI pending,
   or a review or live run awaited) and 15 minutes when quiet. Use a cap of 8 to
   10 hours (`480` to `600`) on the wait loop, since sessions run long. A cap
   expiry prints one line and exits 3: start a new loop. After handling a
   notification, run `status` and start a loop if it says `none`, in that same
   turn; never start one blindly. To change the interval, `stop` and start again.
   Exit code 4 on a start means the loop you wanted is already there, so do
   nothing more.
4. **Quiet wake-up rule:** if the check reports nothing, make no further tool
   calls and end the turn. Whether to say "no change" follows the user's current
   preference; record it in the handoff. Say it only when it is true: the check
   ran and reported nothing, never as a guess.
5. On a change, read the report, act only on concrete changes, update the handoff,
   report meaningful changes or blockers to the user, and start the next wait.
   When a branch report shows a merge, reconcile before anything else: which
   open recommendations, agents, and PRs does it supersede, conflict with, or
   unblock? Another session may have fixed the problem differently.
6. Merged and closed items are pruned automatically; add new PRs as you create
   or adopt them. Periodically run the checks in `references/cross-pr-checklist.md`.
7. Report a loop as running only from a `status` result obtained this turn,
   never from the handoff or from memory.

The detector saves its snapshot when a report is committed. Two agents running it
in saving mode against one `FIRST_MATE_DIR` split the events between them, and one
never sees a change the other consumed. Only the coordinator runs it in saving
mode; everyone else uses `--show`. Reading a PR directly (`gh pr view`) before you
state its state is still required: the detector summarizes, it does not replace
reading.

The check resolves exact-head state, so stale cached PR check fields cannot
mislead it. It cannot see GitHub notifications or review requests on PRs outside
the watch list. Under `ready-push`, a CI failure is always reported. Quiet
wake-ups never delay a direct answer: respond to the user when asked.

### 9. Maintain the Status Map

The status map is the one standing file for the effort: the user's live view and your
durable memory, in one place. It replaces the separate handoff and status doc, so
"the handoff" anywhere in this skill means the status map. Store it in the coordinator
worktree, not another repository checkout, at an ignored path: `tmp/STATUS-MAP.md`. If
`tmp/` is not ignored, add it to the repository-local `.git/info/exclude` rather than
changing project ignore policy solely for the coordinator.

The template, row grammar, and footnote rules are in `references/status-map.md`. The
shape that matters:

- **Needs @human** and **Path to main** come first. Path to main is a tree with one row
  per PR, grouped by stack, with `main` at the bottom of each group.
- **One row per PR holds everything about that PR:** status emoji, number, title, head,
  review state on that head, delegated agent, and any `→you` action. No other section
  repeats it, so a change is one edit.
- **`→you [key]`** marks a row whose next action is the user's. The key points to a
  footnote under the tree holding the exact command or the note for a person. Keys are
  the PR number plus a short suffix, never a counter. "Needs @human" lists only items
  not tied to a PR and points at the tagged rows (`grep '→you' tmp/STATUS-MAP.md`).
- Below the tree: Checkpoint (section 12), Standing rules, Controls, Pending decisions
  and held items, Parked. Nothing else.

Rules for keeping it:

- **Goal and remaining work only.** There is no completed-work section and no log.
  What happened lives in git, the PRs, and the issues. Delete a row and its footnotes
  in the same pass that finishes its sweep (section 10). Remove anything superseded the
  moment it is superseded: old heads, resolved findings, retention notes for workspaces
  that no longer exist, debugging narratives. Keep the file near 150 lines.
- **Standing rules:** record every user process rule with its date, verbatim where you
  can: delivery grants, ready-when-green, filing rule, self-review rule, agent reuse,
  reporting style, things never to touch, standing answers to routine permission
  prompts (for example, "external search services are denied; fetching public project
  sites is allowed"), and the cleanup permission (section 10). Apply a recorded
  policy; ask about anything it does not cover. Rules given mid-session are the most
  valuable content for a successor.
- **Controls:** coordinator agent ID (`$PASEO_AGENT_ID` of the owner), the wait loop
  command with its absolute path, interval and cap, the heartbeat ID and cron, agent
  cap, coordinator and delegated models, permission setup per workspace.
- **Pending decisions and held items:** for each open question, record your
  recommendation, the options, and the trigger that would make it urgent, so the user
  can ask "what did you think?" and get the same answer after a compaction. Held
  security findings follow invariant 10.
- **Context:** tell the user when your context window is about 70% full and prepare the
  handoff then (`references/handoff-and-successor.md`), not at the last moment.
- Update the map after every meaningful event, before the one-line chat report. Re-read
  the PR before writing its state, and name the head the row is true for.

Do not include secrets, sensitive internal topology, or credentials.

### 10. Retire Workspaces Safely, and Sweep on Merge

Archive a workspace only when all conditions are true:

- Worktree is clean, or its valuable artifacts are already copied out and
  byte-compared.
- Required commits are pushed or otherwise durably recoverable.
- No agent is running in it, and no dependent work or PR awaiting feedback is
  retained there.
- Archival is authorized: the coordinator confirms it, or the user has granted
  standing permission. Record any standing permission in the status map.
- PR checks are green or the workspace is definitively obsolete.

Dirty files, untracked files, staged changes, unpushed commits, unavailable
owners, or named retention are hard stops.

**Merge sweep.** The status map holds this invariant: *a row exists exactly while its
resources exist.* Run the sweep whenever the detector reports a PR merged or closed
(`PRUNED`), in that same turn, so the user never has to ask for cleanup. One pass per
merged PR; never use `git branch -D` or `git worktree remove --force`, since a refusal
is the signal to stop:

1. Archive the idle agents and Paseo workspaces that PR owned, including its review and
   fix agents.
2. Remove its git worktrees (`git worktree remove`, then `git worktree prune`).
3. Delete its local branch only if the branch tip equals the PR's final head, and only
   after step 2, when `git worktree list` no longer shows the branch. After a squash
   merge the branch is not merged into anything, so `git branch -d` refuses and `-D`
   would force it; use a compare-and-delete that refuses on any other tip:
   `sha=$(gh pr view <n> --json headRefOid -q .headRefOid); git update-ref -d
   refs/heads/<branch> "$sha"`. Do the same for each *merged* PR that was stacked under
   it; never touch the branch of a PR that is still open, because it will be retargeted
   (`references/stacking.md`). If the tip differs, leave the branch and mark the row
   `⚠ cleanup blocked`.
4. Delete the remote branch only if the repository does not delete it on merge and
   `gh pr list --base <branch>` shows no open PR based on it (deleting a base closes
   those PRs).
5. Delete your own scratch for it: files you created for that PR and named for it (a
   draft body, a log, a backup, `tmp/cmd/<name>.sh`) that no row references. Never delete
   the detector's state and watch files, `.wait.*`, the copied scripts, the status map,
   or `tmp/archive/`.
6. Delete its row and its footnotes from the status map, and surface what the merge
   unblocked.

If a hard stop applies, do not skip silently: leave the row and add
`⚠ cleanup blocked: <reason>` to it, so the leftover is visible. A **closed but
unmerged** PR gets the same checks, but ask the user before deleting any branch or
worktree that holds commits that exist nowhere else. Do not touch agents, workspaces, or
branches you did not create.

Ask once for standing permission to sweep, and record it in Standing rules with its
date. After that, the sweep needs no further word from the user.

### 11. Close the Loop

After upstream merges:

- Rebase or restack dependent branches.
- Resolve immutable release SHAs.
- Update every dependent pin and assertion.
- Re-run focused host validation.
- Execute real live validation at the defined cadence.
- Record `PASS`, `FAIL`, or `BLOCKED`, with transcript paths.
- File real, actionable, untracked defects immediately, except security findings
  (invariant 10). Do not file an issue for work you are about to finish in an
  existing open PR; file only deferred or out-of-scope work.
- Close delivered issues through structured metadata.
- Update the epic status and handoff.
- Surface work that the merge unblocked.
- **Post-merge proof.** Some changes can only be proven by the first real run
  after merge (a deploy, a release, a scheduled job). State that in the PR and the
  handoff, add the run to the watch list (section 8), and write the pass criterion
  as an observable (for example, "two consecutive runs plan zero changes on X"
  or "the app shows 1/1 and logs its ready line"). Keep the item open until it is
  observed. When it fails, read the failing step's log before reporting, and
  separate "my change did not work" from "my change worked and exposed the next
  failure".

Do not declare the milestone complete until production wiring, downstream
consumers, current-head CI, review, and live evidence agree.

### 12. Checkpoint Before Delegating, and Stop on Repetition

Long coordination sessions grow costly when the coordinator re-narrates status and
repeats the same check or hand-off. Two rules keep each step tied to current state.
Neither grants authority: delivery levels, invariants (including invariant 12: a
non-coordinator neither writes the checkpoint nor delegates), and user approvals
apply as written. Neither delays a direct answer to the user.

**Compact state checkpoint.** Before you delegate, or relay a significant
follow-up to an agent or the user, write or refresh this block as the first lines of
the `Checkpoint` section of the status map:

```text
Checkpoint (UTC time, evidence: verified | hypothesis | unverified)
- Active owner: agent or person holding the work, workspace, delivery level
- Next blocking decision: who must decide what, or "none"
- CI / dependency state: exact-head checks, merge guards, upstream items
- Next action: per active owner, the one action, who takes it, and the trigger
```

Keep it to these four fields, a few lines, replaced in place and not appended. Base
it on state you read this turn, and label what you did not read. A follow-up that
is not in the checkpoint's next action needs the checkpoint updated first. Put the
checkpoint's relevant lines, not a history, in the delegation prompt.

**Repeated-action stop rule.** Before you repeat a status check, a wait, a
delegation, or a relay of the same content, stop and reread the checkpoint, then
state in one sentence what changed or why this action differs from the last one. Do
the action only if that sentence names new evidence (a notice, a changed head, a
new decision, a different target, or an agent that went idle or finished without
reporting). Otherwise do not repeat it: end the turn, ask the user for the missing
decision, or escalate the blocker. Do not send the same task again to an agent that
is still running its prior prompt; read its status first (section 5). An idle agent
that has not reported is new evidence, and the section 5 nudge is allowed. A
repeated action with no stated difference is a stall, not progress.

The rule covers discretionary re-checks, re-delegations, and re-relays. It does not
cover the Loop Rule's first-command `status` and restart, the scheduled check on a
wake-up, the heartbeat, or the quiet wake-up end-turn (section 8). A quiet wake-up
does not read the checkpoint.

## Reporting

Keep chat short and put the state in a file the user can leave open.

- **Keep the status map current.** One Markdown file, updated in place on every change
  (section 9). Move rows between groups as state changes and delete a row when its
  resources are gone. Template and rules: `references/status-map.md`.
- **One line per event** with a full link, plus any decision you need from the
  user. Add only what the PR and its commits do not already say. Never recap a
  push, comment, or review that is already posted, and never repost a table.
- **A quiet wake-up says nothing** (or one honest line if the user asked for it).
- **Do not report from memory.** Re-read the PR before you state its state, and
  name the head SHA when you say "done". If you were wrong, say so plainly and fix
  it.
- **When asked why something was missed,** give the root cause with timestamps,
  not an apology.

## Working With the User and Reviewers

- **Check existing evidence before asking the user to repeat work.** Search the
  PR, its docs, and results folders. If earlier runs do not cover the new check,
  say exactly what was logged, what it did not cover, and why the new run is
  needed. Results must be tied to the tested revision.
- **Read live systems with shape-only commands.** When you need facts from an
  environment only the user can reach, ask for output that cannot carry secrets:
  names, counts, and key lists, never values and never an environment dump. Give
  one pasteable command that filters to that shape (for example, `jq` selecting
  credential key names), and say what the output can and cannot show.
- **Drafts for human threads.** Before posting on a reviewer's or user's thread,
  show the draft, give your recommendation and the options (post, change,
  remove), and wait. Post with the repository's attribution prefix, and keep the
  wording neutral about anything held under invariant 10.
- **Name the cause before blaming it.** A root-cause statement cites the log line
  or `file:line` that locates it, and says which resource it concerns. Correct a
  mislabeled cause as soon as you notice it, in the report and in the handoff.
- **Report what the sandbox lacks.** A missing tool (a package manager, a
  validator, a container runtime) is a fact, not a reason to skip a check
  silently. Say which checks did not run, and ask before installing anything.
- **Host-run scripts.** When the user must run something on their machine, give
  one line starting with a `cd` to the right worktree, or a script plus a one-line
  invocation. Put no `#` comments inside any block the user will paste: an
  interactive zsh passes `#` through as an argument, so give expectations in
  prose. Copy files the host must read (a PR body, a script) into the worktree and
  exclude them from Git, because the host cannot see the sandbox's temporary
  directories (`references/host-commands.md`). Scripts must:
  - use `timeout --foreground`; plain `timeout` backgrounds the child's process
    group, and job control freezes it (state `T`) when it touches the terminal;
  - show live output (`tee`) and set non-interactive flags for the tool under test;
  - give resources names valid for the tool (for example, lowercase);
  - have a per-step timeout and an interrupt trap that cleans up;
  - print PASS, FAIL, or BLOCKED with the tested revision.

  State that the script was only syntax-checked if it was not run live.
- **Diagnose a stalled run before blaming the code.** Check process state and the
  last log write time. Separate "my script's fault" from "possible regression".
- **Reviewer feedback.** A `CHANGES_REQUESTED` review stays on the PR until the
  reviewer re-reviews, so a push does not clear it. Reproduce a reported bug
  before fixing it, add a regression test, and confirm the old form fails it.
  Reply on the PR after the push lands, citing commits. Do not invent authority a
  reviewer implies. A proposed decision record has no authority until accepted,
  so statements about it are conditional.
- **Release PRs created by the workflow token may not trigger required checks.**
  Raise it early; the exemption or manual trigger is the user's decision.
- **State only what you have verified.** If you have not looked since the last
  report, say so. Correct a mistaken claim as soon as you notice it.
- **Tie evidence to a head.** Another agent's result (for example, a run on a
  platform you cannot reach) counts only for the exact SHA it names. Label an older
  report "old head, does not carry over". `NOT EXERCISED` is a result; never turn
  it into PASS. Hosted CI is the authority, and the sandbox cannot run other
  platforms, so say that on the PR.
- **Tiers and host recipes.** Split risky acceptance into a safe tier on the real
  account and a destructive tier in an isolated account, VM, or CI runner, and
  watch for the recipe pitfalls in `references/host-commands.md`.
- **Lead reports with what changed and what needs a decision.** List decisions
  once under "What I need from you".

## Critical Path

Report a compact dependency view. Arrows mean prerequisite to dependent, not Git
ancestry:

```text
completed prerequisite -> active PR -> review or release gate -> dependent PR
        -> live validation -> milestone
```

Status labels: `COMPLETE`, `ACTIVE`, `WAITING`, `BLOCKED`, `FAILED`. When the
user asks for a map, use a mermaid flowchart with an emoji legend (for example
✅ merged, 🟢 approved and green, 🟡 awaiting review, 🔄 in progress, 🔵 not
started, ⛔ blocked, 🔒 needs a user decision, 📝 draft). Solid arrows mean "must
land before"; dotted arrows mean "informs". Link every issue and PR.

## Actions

Name only actions performed or newly actionable state. Avoid repetitive "no
change" reports. Example: "Upstream merged; restacked the dependent PR and
refreshed CI."

## Verification

Before declaring coordination complete, verify:

- All critical-path issues have truthful structured state.
- Every active PR has a current-head CI and review status.
- Draft guards match actual dependencies. Every ready PR either has green
  current-head CI or a recorded `ready-push` grant.
- Same-repository stacks match Git ancestry.
- Cross-repository order is documented without fake stacking.
- Deferred work is tracked.
- Current release pins are immutable and verified.
- Live results are observed, not simulated.
- Required workspaces are retained; safe obsolete workspaces are archived.
- The status map reflects the final state, holds no history, and has no row whose
  resources are gone (the merge sweep is complete).
- Exactly one coordinator is recorded, and `first-mate-wait.sh status` was run
  this turn before any statement about the loop.
- The wait loop and its heartbeat are stopped, and the state file cleared, when
  coordination ends.
- The checkpoint was current before each delegation and significant relay, and no
  discretionary action was repeated without a stated difference (section 12).

## Troubleshooting

| Problem | Response |
|---------|----------|
| A control named in the handoff (schedule, wait loop) is not visible | Record the gap, do not recreate it silently, and ask the user. |
| New agent resolved to an unexpected or expensive model | Stop and archive it, then relaunch in the same workspace with an explicit model and reasoning level. |
| Agent prompts for permission despite "build" mode | Check pending permissions and the daemon log; ask the user to set the workspace toggle. Do not approve it yourself. |
| SSH fetch fails host-key verification | Fetch needed refs over authenticated HTTPS without changing remotes. |
| Audit contradicts the issue's premise | Update the handoff and issue plan with the corrected scope before delegating. |
| Branches diverge across worktrees | Compare commits and content; replay only missing reviewed commits with lease protection. |
| Dependent PR conflicts after upstream merge | Preserve work, restack on current base, rerun focused checks, and refresh draft CI. |
| Disk cleanup threatens blocked work | Retain dirty or dependency-blocked workspaces and record them in the handoff. |
| Several wait loops, or duplicate wake-ups | Run `first-mate-wait.sh status`. With the lock there is at most one loop; duplicates come from an older copy of the script or a different `FIRST_MATE_DIR`. Stop the extras, and check for a forked session acting as a second coordinator. |
| The loop wakes on the coordinator's own actions (archiving or finishing a delegated agent) | Agent and permit watching is off by default for exactly this reason. Run `first-mate-check.py agents off` and `permits off`, then re-baseline. Only enable them for a heartbeat flow with no harness finish notices. |
| A forked session inherits "wait loop running" from the handoff | Treat it as unverified. The fork is a non-coordinator: no loop, read-only `--show`, and ask the user before taking over. |
| Start exits 5 (another owner holds the loop) | Do not force it. Ask the user who the coordinator is; use `take-over` only on their word. |
| A quiet turn fills with empty tool calls | Stop. Run the check once and end the turn (section 8). |
| Repeated status checks, hand-offs, or the same delegation with no new evidence | Stop. Reread the checkpoint, state what differs, or end the turn or ask the user (section 12). |
| Host-run script stalls with processes in state `T` | Job control froze the child. Use `timeout --foreground` and show live output. |
| Reviewer's change request remains after the fix | Reply with the commits and wait for re-review; a push does not clear it. |
| Release PR has no checks | Workflow-token PRs may not trigger them. Ask the user: exempt or trigger manually. |
| Wait script reports an API error | One transient error is noise (the previous value is kept); repeated errors are a blocker. |
| The loop finished and nobody noticed | Check `last-run=` in `status` and the heartbeat. Restart in the same turn, run the check once with `--show`, and report the gap with timestamps. The Loop Rule and the heartbeat exist to prevent this. |
| `status` warns that the last run is stale | The loop is stuck or the detector is failing. Run `first-mate-check.py --show` to see the error, then `stop` and start again. |
| `status` shows `last-kill=` | A detector run hung and was killed; the loop retries by itself. Repeated kills mean a network or `gh` problem: run `first-mate-check.py --show` and read the error. |
| A report arrives twice | Expected after a kill between report and commit: the two-phase save prefers a duplicate to a miss. Compare the heads; nothing was lost. |
| A stray `tmp/tmp` appears, or `add pr` says "unknown repo alias" | Different `FIRST_MATE_DIR` or working directory from the one that holds the watch file. Use an absolute `FIRST_MATE_DIR`; the scripts now resolve it, but older copies do not. |
| After upgrading the scripts, every PR reports a change once | The saved state holds the old merge-state wording. Run `first-mate-check.py --reset` and take the baseline. |
| `gh pr view --json reviewRequests` fails on a GraphQL scope error | Use REST: `gh api repos/OWNER/REPO/pulls/N` (`.requested_reviewers`), and request with `gh api -X POST .../requested_reviewers -f 'reviewers[]=LOGIN'` (`references/host-commands.md`). |
| A push is rejected for a missing scope (for example, workflow files) | Stop after one attempt. Give the exact host command and verify the remote head afterwards (`references/host-commands.md`). |
| An agent raised a search-service permission prompt | Deny it with a message (Permissions in section 5); never approve an external-service prompt on your own. If the prompt cannot be cleared, archive the idle agent. |
| An agent errors with a transient network error | Re-prompt it ("restart from the top, the worktree is clean") before replacing it. Keep one agent per branch. |
| Workspace creation fails with a git configuration error | Run `git worktree prune`, delete the stale local branch of the same name if it matches the remote, and retry. |
| A successor coordinator gets no finish notices | Agents carry the old coordinator's `paseo.parent-agent-id`. Poll `paseo_get_agent_status` on each wake-up (`references/handoff-and-successor.md`). |
| Coordinator context is compacted | Read the handoff, GitHub metadata, and the active Paseo inventory before acting. |

## References

- `references/delegation-prompt.md`: rules and template for every delegation prompt.
- `references/status-map.md`: the status map (live view and handoff in one file) and chat reporting rules.
- `references/handoff-and-successor.md`: handing the effort to a new coordinator.
- `references/host-commands.md`: credential limits, host commands, recipe pitfalls,
  evidence, and verification tiers.
- `references/stacking.md`: stacking reviewed PRs with `github/gh-stack`.
- `references/cross-pr-checklist.md`: periodic cross-PR checks.

## Related Patterns

- Repository code-review procedures for final human review and PR quality.
- Paseo product documentation for workspace, agent, and schedule
  operations.
