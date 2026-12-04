# Status Map

One standing file that is both the user's live view and the coordinator's durable
memory. It replaces the separate handoff and status doc, which repeated each other
and drifted. Throughout this skill, "the handoff" means this file.

Location: an ignored path in the coordinator worktree, `tmp/STATUS-MAP.md`. GitHub
stays authoritative; the map is a view of it plus the things GitHub does not hold
(standing rules, controls, held decisions).

## Principles

- **One place per fact.** A PR's head, review state, agent, and next action live on
  its one row, nowhere else. There is no heads list, no in-flight table, and no
  waiting table to keep in step with the rows.
- **Single-row edits.** Every row stands alone, so copying, editing, or deleting one
  row changes exactly one thing.
- **Goal and remaining work only.** History belongs to git, the PRs, and the issues.
  There is no completed-work section and no log. A row exists exactly while its
  resources exist; the merge sweep (SKILL.md section 10) deletes it.
- **Update the map first, then say one line in chat.** Re-read the PR before writing
  its state, and name the head SHA the row is true for.

## Template

````markdown
# Status map (<effort>)

Updated: YYYY-MM-DD HH:MM UTC · main <sha8> · Coordinator <agent id> · Agents N (cap M) · Loop <interval>m/<cap>m

## Needs @human
Per-PR actions are the `→you` rows below: `grep '→you' tmp/STATUS-MAP.md`.
- Items not tied to one PR: a release approval, an optional live re-run, a decision.

## Path to main
```text
<stack or group name>
  <row>
  <row>
  └▶ main

<next group>
  <row>
  └▶ main

LEGEND  ✅ approved · 🔄 feedback addressed, re-review requested · 🆕 awaiting first review
        🛠️ fix in progress · 📝 draft · ⏸️ parked · 🧹 merged, sweep pending
[792a] cd <worktree> && git push origin <branch>
[acc]  bash tmp/cmd/acc-push.sh
[bk]   tell @reviewer: PATH fix is in, re-review please
```

## Checkpoint
(SKILL.md section 12: four fields, replaced in place.)

## Standing rules
Dated, verbatim where you can: delivery grants, filing rule, self-review rule, agent
reuse, reporting style, things never to touch, standing answers to permission
prompts, and the cleanup permission (merge sweep).

## Controls
Coordinator agent ID, wait loop command (absolute path), interval and cap, heartbeat
ID and cron, agent cap, models, permission setup per workspace.

## Pending decisions and held items
Each open question: recommendation, options, trigger. Held security findings by
title only, with a pointer to a private note outside the repository.

## Parked
One line each, with a link and the trigger that unparks it.
````

Keep the whole file near 150 lines. Link every PR and issue with a full Markdown
link in prose; the rows below use `#N` so they stay narrow.

## Row grammar

One row per PR, issue, or workstream. Fields are separated by two or more spaces so a
row can be edited by hand:

```text
<emoji> #N <title>    <head8>  <review state>   agent <id>   →you [key]  ⚠ cleanup blocked: <reason>
```

- Order inside a group: tip of the stack first, bottom last. The bottom row merges
  first. Standalone PRs are one group with no stack, in any order.
- `<review state>`: reviewer and verdict on **this head** (`basiliskus ✅`,
  `pburkholder ✖ minor`, `none yet`). A review of an older head is written
  `stale (was a0ff464e)`.
- `agent <id>`: the delegated agent working on the row, when one is.
- `→you`: the next action is the human's. This is the only marker that puts a row in
  "Needs @human"; do not also copy it there.
- `[key]`: a footnote. Put it on any row, with or without `→you`.
- Heads of rows with no PR yet (workstreams) are the branch name.

Example:

```text
credential stack (#695)
  ⏸️ #775 SDK transport v2       parked, #781
  🔄 #730 SDK transport          dd0ca08b  basiliskus ✖ minor   agent d119f19
  ✅ #728 provider validator     85ce5995  basiliskus ✅        →you [728m]
  ✅ #726 credential revisions   a0ff464e  basiliskus ✅
  └▶ main

standalone
  🛠️ #712 guided uninstall       8ca0907c  stale (was 4a5bb048)  agent 06534ea
  🆕 #792 Tier-3 oracle fix      8d1a3293  none yet
  🛠️ macOS acceptance stages     ci/uninstall-acceptance-stages  agent 274d59c   →you [acc]
  └▶ main

[728m] cd <worktree> && gh stack merge 728 --squash   (merges #726 to #728; checked with gh stack view)
[acc]  bash tmp/cmd/acc-push.sh   (needs your PAT)
```

## Footnotes

A footnote key is the PR or issue number plus a short suffix when a row needs more
than one (`728m`, `acc`, `bk`). Never a running counter, so deleting a row and its
footnotes never renumbers anything.

- A command starts with `cd <worktree> &&` so it can be pasted from anywhere. No `#`
  comments in it.
- A long or quote-heavy command goes in a file under `tmp/cmd/`, and the footnote
  holds `bash tmp/cmd/<name>.sh`. Copy files the host must read into the worktree
  (see `references/host-commands.md`).
- A note for a person ("tell @reviewer ...") is written the same way.
- Delete a footnote with its row. A footnote with no row is stale.

## Rules for using it

- Rows move between groups as stacks change; a row is removed when its sweep is done.
- A `→you` row is something only the user can do. Your own to-dos are not rows.
- If the same fact now appears twice, delete one copy.
- Do not recap in chat what the map shows. Do not repost the map.

## Chat reports

- One line per PR event, with a link, plus the decision you need. Add only what the
  PR comments and commits do not already say.
- Do not recap a push, a comment, or a review that is already on the PR.
- A quiet wake-up says nothing, or one honest line if the user asked for it.
- State a mistake plainly and fix the map. When asked why something was missed, give
  the root cause with timestamps, not an apology.
