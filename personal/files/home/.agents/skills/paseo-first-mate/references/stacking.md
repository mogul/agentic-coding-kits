# Stacking Reviewed PRs With gh-stack

The mechanics (commands, flags, troubleshooting) belong to the `github/gh-stack`
project. Read its skill and references first:
`skills/gh-stack/SKILL.md`, `references/commands.md`, `references/stack-design.md`,
and `references/troubleshooting.md`. If the skill does not load from the local
registry, fetch the files with `gh api repos/github/gh-stack/contents/skills/gh-stack/<path>`.
Installing the extension and the skill, and upgrading `gh`, is a prerequisite step:
see Prerequisites in SKILL.md.

This page holds only what is specific to First Mate: stacking PRs that already
have reviews. These observations came from gh-stack 0.3.0; recheck them on yours.

## Procedure that worked

1. Work in a scratch clone, not the user's worktrees. Set `rerere.enabled true`
   and `remote.pushDefault origin` in it.
2. Make each branch contain the one below it with plain merges. Never rebase a
   branch that has reviews.
3. `gh stack init --base <default> <bottom> <middle> <top>` adopts the existing
   branches and finds their PRs.
4. `gh stack view --json` should show `needsRebase=false` for each layer.
5. Have a read-only blocker-only reviewer compare each layer's diff with its PR's own
   diff (equal patch IDs).
6. Ask the user before `gh stack submit --auto --remote origin`. It pushes
   atomically with force-with-lease and retargets PR bases.
7. For a later change: fix the owning layer, merge it into the layers above, then
   `gh stack push --remote origin`.

## Caveats

- If CI runs only for PRs into the default branch, layers above the bottom show
  only the title check until they are retargeted. Retargeting is the user's call.
- A stack needs real ancestry. Two PRs on the same base that conflict with each
  other, or that touch separate histories, are not a linear stack.
- Host verification on another platform is easier as one stack-level block run at
  the tip, with per-layer heads as an optional part.
- Do not use `env -u` to strip a token for `gh stack` unless you have verified it
  still authenticates (see Secrets in SKILL.md).

## Merging a stack without losing approvals

Check the repository's ruleset first (`gh api repos/OWNER/REPO/rulesets`). Two settings
decide the order: the allowed merge methods, and whether a push dismisses approvals
(`dismiss_stale_reviews_on_push`).

- **Never merge top-down.** The top PR's base is the PR below it, so merging it lands
  in that branch, not in the default branch.
- **Per-PR bottom-up costs approvals.** With squash-only merging, the merged commit
  differs from the PR's own commits. The next PR must be rebased onto the new default
  branch, a rebase is a push, and a push dismisses its approvals. Every layer pays it.
- **Prefer `gh stack merge <pr-number> --squash`** from a worktree on the stack. A bare
  number is read first as a stack number and only then as a PR number, so a PR number can
  match an unrelated stack. Before you give the command, run `gh stack view` from the
  branch of the top PR you intend to merge and confirm it lists exactly the layers you
  expect; if the number is ambiguous, use the stack number it shows. The merge cannot be
  undone. It
  merges every member up to and including that PR in one all-or-nothing operation, so
  nothing in between needs rebasing or pushing. It does not bypass merge requirements:
  each PR still needs its approvals and required checks, and a failure merges none of
  them. With a merge queue, the stack is queued. Choose how far up to go; PRs above the
  chosen one stay open and must be retargeted afterwards.
- **No pushes between approval and merge.** Every push to a stack member dismisses its
  approvals. Land fixes for the top layers first, since a push to the top layer
  dismisses only its own, or hold the merge until every layer has a current approval.
- After the merge, retarget the remaining PRs to the default branch, rebase their
  remaining commits, and run the merge sweep (SKILL.md section 10).
- Merging from the host is the user's action. Give the command as a status-map
  footnote (`references/status-map.md`) that starts with `cd <worktree> &&`.

## Checks that look failed but are not

A double push can leave cancelled duplicate runs that still show as failures on the PR.
Before treating a red check as real, list the runs for that exact head
(`gh run list --commit <sha>`) and read the conclusions: if a run of the same workflow
on the same head succeeded, the red entry is a stale duplicate. Say that, with the run
ids, in the report. Do not re-run or push to clear it.
