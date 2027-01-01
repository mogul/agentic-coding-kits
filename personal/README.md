# personal (acq mixin kit, `hybrid/v1`)

An [`acq`](https://github.com/GSA-TTS/agentic-coding-quickstart) **skill kit**
that holds the author's personal layer: the skills a coding agent should have in
every sandbox, applied last on top of the global kits.

It is an opt-in `--kit` mixin. It installs no agent, writes no provider
configuration, and publishes no ports. It runs two background startup commands: one
installs Paseo plugins (see [Paseo plugins](#paseo-plugins)), the other installs the
`gh stack` extension and its skill (see [gh stack](#gh-stack)). It allow-lists five
network hosts, `github.com`, `api.github.com`, `release-assets.githubusercontent.com`
and `registry.npmjs.org` for those commands, and `relay.paseo.sh` so the Paseo daemon
can reach the [Paseo relay](#paseo-relay).

## What it ships

```text
~/.agents/skills/
  paseo-first-mate/            the author's own skill (version 1.7.0), its references, and two helper scripts
    SKILL.md
    references/*.md              longer procedures the skill links to (delegation, status map,
                                 handoff, host commands, stacking, cross-PR checks)
    assets/first-mate-check.py   change detector (prints nothing when nothing changed)
    assets/first-mate-wait.sh    background wait loop around the detector; one loop per
                                 FIRST_MATE_DIR, owned by the starting agent (flock)
  <27 skills from mattpocock/skills>   vendored at a pinned commit, see below
  show-me/                             HumanLayer visual communication skill, pinned and vendored
  diagram-design/              offline editorial diagram guidance and guarded export
~/.agents/licenses/                            MIT notices for the third-party material
  mattpocock-skills-LICENSE                    Matt Pocock (the vendored skills)
  humanlayer-skills-LICENSE                    HumanLayer (show-me and adapted pr content)
  diagram-design-LICENSE                       Cathryn Lavery (Diagram Design)
```

`~/.agents/skills` is the cross-agent skills root that the supported agents scan,
so no per-agent linking is needed.

The skills are written at their final path by the kit's `files[]` records, so they
need no command. The two startup commands are the installers below; each is
detached and always exits 0, so nothing they do can fail a sandbox create.

## gh stack

At startup a background script, `~/gh-stack-install.sh`, installs the `gh stack`
extension and the `gh-stack` agent skill that the first-mate skill uses to stack and
merge dependent PRs. Both are pinned: the extension to tag `v0.3.0`, with its binary's
sha256 checked against a recorded digest (the binary is removed on a mismatch), and the
skill to the commit that tag points at. It needs `gh` 2.90.0 or later and does not
upgrade it; the first-mate skill's Prerequisites section says how. It is idempotent,
retries, always exits 0, and logs to `~/.local/state/paseo/gh-stack.log`. Reasoning and
limits: [`docs/decisions/0006`](docs/decisions/0006-install-gh-stack-at-startup.md).

## Paseo plugins

At startup a background script, `~/paseo-plugins-install.sh`, installs the author's
Paseo plugins into the sandbox's Paseo daemon. It needs the separate
[`paseo` kit](https://github.com/GSA-TTS/agentic-coding-patterns/tree/main/integrations/isolation/acq-kits/paseo) applied too: that
kit starts the daemon this script talks to. Without it the script waits up to ten
minutes, logs that the daemon never answered, and installs nothing.

What it does, in order:

1. Takes a run lock (one installer at a time) and waits for `paseo plugin ls` to answer.
2. If the daemon's global `pluginsEnabled` switch is off, sets it with
   `paseo daemon config set` under the paseo kit's `config.json` lock and runs
   `paseo reload`. **Plugins are trusted, unsandboxed code**: a plugin's server code
   can reach the sandbox's files, processes, credentials and network, and its client
   code runs inside the Paseo app. Using this kit is the consent to turn the switch
   on.
3. Installs each listed plugin that is not already installed, from a source pinned to
   a full commit (`git:owner/repo` plus the SHA) or an exact npm version. It does not
   use a bare registry id such as `xzthemeofsss/quote-notes`, which would install
   whatever the registry points at that day. `scripts/verify` fails on an unpinned
   entry. Each install is retried up to three times, waiting for the daemon in between,
   because the paseo kit can restart the daemon while it pins the worktree root.

Log: `~/.local/state/paseo/paseo-plugins.log`. Check the result with `paseo plugin ls`.
Plugins live under the daemon's home, which is not persisted past the sandbox, so
each new sandbox installs them again.

| Plugin | Source | Pin | Notes |
| --- | --- | --- | --- |
| [`mermaid`](https://paseo.sh/plugins/dutchakdev/mermaid) (0.6.0) by dutchakdev | `npm:paseo-plugin-mermaid` | `0.6.0` (sha512 `ajCQpoInALLGPxgjleaBv7SS+/yPpZzTWkGoAaTzjC1t0/jE87dnI/3taCphyx0i6+3PjZVx3/EDp0wy+ZDxlw==`; recorded for reviewers, not checked at install) | Draws `mermaid` code blocks in chat as diagrams and opens `.mmd` files as diagrams. Client-only: no server code, network or subprocess. Needs Paseo 0.11 or later. If Better Paseo's "Plugin markdown for replies" is on, it can take replies before Mermaid sees them; see below. |
| [`emoji`](https://paseo.sh/plugins/yoseptf/emoji) (0.1.0) by YoseptF | `git:YoseptF/paseo-emoji` | `425e37563234d05a3ceaf15040db221625537db9` | Slack-style `:emoji:` autocomplete in the composer from a bundled dictionary. Client-only; no server entry, runtime dependencies, network requests or build commands. Desktop/web only. Needs Paseo 0.8.0 or later. |
| [`agent-office`](https://paseo.sh/plugins/gyuha/agent-office) (0.4.0) by gyuha | `git:gyuha/agent-office` | `9b66374d51318311ca6959b3c7c2307e8bb74957` | Shows agents as characters in an office. Observes agent and workspace metadata and lifecycle events; no file writes, subprocess or external requests. Needs Paseo 0.15.2 or later on daemon and client. |
| [`lobby`](https://github.com/linhmh8/agent-lobby) ("Agent Lobby", 0.1.7) by linhmh8 | `git:linhmh8/agent-lobby` | `411692e3b61dcd5d4c182279769e6e4d0776ec97` | A second pixel-art office view of your agents, with chat. Client-only; no server entry, subprocess or build commands; keeps its preferences in `localStorage`. Needs Paseo 0.11.2 or later. Overlaps Agent Office. |
| [`a2ui`](https://github.com/JoeHutchinson/paseo-a2ui) ("A2UI", 0.1.0, Apache-2.0) by JoeHutchinson | `git:JoeHutchinson/paseo-a2ui` | `82f3a2be3f3323ab701bb192ea002c7c64cbdda0` | Lets agents render interactive A2UI forms, choices and cards in chat. Server hooks on agent open, turn and archive plus a client renderer; no subprocess, network or build commands. Needs Paseo 0.17.3 or later. |
| [`better-paseo`](https://github.com/roundreddot/better-paseo) ("Better Paseo", 1.12.0) by roundreddot | `git:roundreddot/better-paseo` | `f0475c80e9918bf095b92a8501732637e4d2f514` | One board for every agent, plus a faster chat timeline. **Large**: its manifest runs `npm ci --omit=dev --ignore-scripts` and `node scripts/build-client.mjs --install` at install, from a lockfile that resolves only from `registry.npmjs.org`. Its server reads under the home directory, writes small state files under the Paseo home, and can open editors. Link-title hover fetches and update/agent-version checks contact external hosts (checks on by default); translation runs only on request, and Google site icons are off by default. The sandbox allow-list blocks hosts outside its list. Needs Paseo 0.20.0 or later. |
| [`paseo-custom-title`](https://github.com/NightWatcher314/paseo-custom-title) ("Custom Title", 0.3.0) by NightWatcher314 | `git:NightWatcher314/paseo-custom-title` | `6bf05d526ef00d0c9f7d0d493473d8937f0b76b7` | Customises workspace-title prompts, reusing Paseo's metadata-generation model. Server code runs the local `paseo` CLI (15 s timeout) to rename agents and optionally rename the active Tab; no network or build commands. Needs Paseo 0.16.0 or later. |
| [`skill-hub`](https://github.com/LucasLan666666/paseo-skill-hub) ("Skill Hub", 0.2.3) by LucasLan666666 | `git:LucasLan666666/paseo-skill-hub` | `0301645422dd3623969c9d55fcd1d36105443072` | Links skill folders into the directories agents read. Runs `git` and **creates and removes symlinks** in `~/.agents/skills`, `~/.claude/skills` and any other target you configure. The installer seeds its config (`~/.config/paseo-skill-hub/config.json`) with two sources and the default targets, only when that file does not exist; later edits in the UI are never overwritten, and a source added to the script later does not reach an existing config. The sources are `~/.agentic-coding-playbook/skills` (12 flat skills; shown as missing if the playbook is not installed) and a pinned clone of [`GSA-TTS/agentic-coding-patterns`](https://github.com/GSA-TTS/agentic-coding-patterns) (CC0-1.0), sparse-checked-out to `.agents/skills` under `~/.local/share/skill-sources/agentic-coding-patterns` (30 skills, 18 of them one folder down in `communications/`, `frontend/`, `meta/` and `outreach/`). Skill Hub only lists local directories, so the installer clones first with `clone_skill_source NAME OWNER/REPO <40-hex> [PATH]`, which refuses an unpinned or malformed argument and never moves an existing checkout. Skill Hub finds nested skills recursively but deploys each as a flat `<target>/<folder>` link, so the nesting never reaches the agents. A source only lists skills: nothing is linked until you deploy. Do not add a source that shadows this kit's vendored skills. Needs Paseo 0.17.4 or later. |
| [`tree-sidebar`](https://github.com/NightWatcher314/paseo-tree-sidebar) ("Tree Sidebar", 0.23.0) by NightWatcher314 | `git:NightWatcher314/paseo-tree-sidebar` | `0000bc3f666e73187663d69f03bd421bc702495a` | Nests sub-agents under the agent that started them, across worktrees and projects. Runs `git` for worktree lookups, reads local Claude Code output when the task panel is open, and opens a local WebSocket to the daemon; no build commands or external network. Needs Paseo 0.21.0 or later. |

**Compatibility and verification:** the newest plugin, Tree Sidebar, needs Paseo
**0.21.0 or later** on both daemon and client; Better Paseo needs 0.20.0 or later;
Skill Hub and A2UI need 0.17.x.
This kit does not upgrade either runtime. A plugin whose floor is above the daemon's
version is refused by the daemon and the others still install; see
[Plugins need a newer Paseo](TROUBLESHOOTING.md#plugins-need-a-newer-paseo). All nine
were source-reviewed at these exact pins. Better Paseo, Custom Title and Tree Sidebar
were reviewed at the pins above on 2026-12-31; the rest remain at the 2026-12-16 heads.
A live run of `paseo-plugins-install.sh` on a Paseo 0.21.5 daemon installed all nine plugins and
each reported `running`. Agent Office needs real disk: the daemon clones the whole repository (about
490 MB on GitHub, 647 MB on disk), and on a nearly full sandbox disk its first run failed all three
attempts with `No space left on device`. Allow roughly 1 GB free; after that the installer's rerun
installed it and skipped the rest. The plugins and Skill Hub's config survived a sandbox stop and
start. The operator opened the app and reported the plugin UIs (including the Skill Hub matrix, Tree Sidebar and Agent Office) looked right; that was a visual check, not a test of every feature.

**Replacing the earlier set.** The kit used to install `quote-notes`, `skills` and
`beautiful-chat` as well, and Mermaid at 0.5.0. The installer only adds plugins, so a
sandbox that already has those keeps them: remove one with `paseo plugin remove <id>`.
Reasoning: [`docs/decisions/0008`](docs/decisions/0008-revise-paseo-plugin-set.md).

**Mermaid and Better Paseo.** Better Paseo's "Plugin markdown for replies" setting can
draw assistant replies before Mermaid sees them, leaving Mermaid blocks as plain code. If
that happens, turn that setting off in **Settings, Plugins, Better Paseo**; Paseo then draws
replies itself and Mermaid draws the diagrams. This is untested here. Better Paseo keeps
settings in the plugin's own store or the browser, so the kit cannot set it for you.

To add or change one, edit the `install_plugin` lines at the bottom of
`files/home/paseo-plugins-install.sh`, read the plugin's source, and run
`scripts/verify`. The reasoning is in
[`docs/decisions/0003`](docs/decisions/0003-install-paseo-plugins-at-startup.md).

## Diagram Design

[Diagram Design by Cathryn Lavery](https://github.com/cathrynlavery/diagram-design)
is selectively vendored at `d11bed3ec1e1da14d7c35999b493090a4f28f69a`
(2.6.308), under MIT. It generates editorial HTML/SVG diagrams across 54 visual
types and imports draw.io, Mermaid, Excalidraw and PlantUML sources. The local
adaptations use system fonts, manual project-local brand tokens, shipped read-only
preset token references, and no global profiles or remote onboarding. Logos,
galleries, example files, font binaries and upstream interactive, PDF, MCP or
issue-reporting helpers are not shipped.

Animation remains available using the reviewed template controller. The human can
open the generated HTML manually. SVG export is offline and user-requested through
`scripts/export_diagram.py`; the upstream transformer is internal, not a sanitizer.
The guarded Python export workflow targets Linux and Python 3.12 or later;
Windows/macOS automated export is unsupported. PNG export is **off by default** and requires explicit approval for the specific
input/output in the current session. Only the complete static animation frame is
supported, not intermediate-frame or full-page capture.

The PNG guard requires Linux Bubblewrap and a separately provisioned runtime outside
the project containing `bin/python` (with Playwright) and `chromium/chrome`.
It mounts only the snapshot/runtime/temporary output plus read-only system runtime
libraries, isolates network and process namespaces, clears the environment, and
limits time/output/pixel area. It never installs packages or falls back to an
unrestricted renderer. Browser export remains **BLOCKED** here: Chromium/Playwright
are not provisioned, so no successful live PNG capture is claimed. A hard release
gate additionally refuses browser execution until live capture and aggregate
resource/isolation tests pass; approval/provisioning alone do not enable it.

Maintainers edit `vendor/diagram-design-local/` and regenerate with
`python3 personal/scripts/vendor-diagram-design`; do not edit generated skill files.
`vendor/diagram-design.json` records provenance and hashes. See
[vendoring details](docs/vendored-skills.md#diagram-design) and
[decision 0004](docs/decisions/0004-vendor-offline-diagram-design.md).

## Matt Pocock's skills

These are **[Matt Pocock](https://github.com/mattpocock)'s work**, not mine. Thank you
to him for publishing them under the MIT licence. Verbatim copies of
[mattpocock/skills](https://github.com/mattpocock/skills) (Copyright (c) 2026 Matt
Pocock, pinned in [`vendor/mattpocock-skills.json`](vendor/mattpocock-skills.json)):
the 27 skills his Claude Code plugin promotes, which is every skill in his
`engineering/` and `productivity/` buckets. His `misc/` bucket (frozen upstream) and
`in-progress/` bucket are not included.

- **Engineering (20):** `ask-matt`, `codebase-design`, `diagnosing-bugs`,
  `domain-modeling`, `grill-with-docs`, `implement`, `implement-spec`,
  `improve-codebase-architecture`, `pr`, `prototype`, `research`, `retro`,
  `setup-matt-pocock-skills`, `tdd`, `to-spec`, `to-tickets`, `triage`, `wayfinder`,
  `wizard`, and code review (installed as `pocock-code-review`, below).
- **Productivity (7):** `grill-me`, `grilling`, `handoff`, `teach`,
  `to-questionnaire`, `wait-what`, `writing-for-agents`.

- **Code review is `pocock-code-review`.** The playbook kit ships a different skill
  called `code-review` into the same directory. His reviews a diff on a Standards
  axis and a Spec axis; the playbook's is an attribution, PR, security and merge
  checklist. Both stay available, and every reference inside his skills was
  rewritten so `implement` still ends with his review. This is the only change to
  upstream text. Every difference from upstream is listed in
  [`docs/vendored-skills.md`](docs/vendored-skills.md); the reasoning is in
  [`docs/decisions/0002`](docs/decisions/0002-personal-kit-and-vendored-pocock-skills.md).
- **16 of the 27 are user-invoked** (`ask-matt`, `grill-me`, `grill-with-docs`,
  `handoff`, `implement`, `implement-spec`, `improve-codebase-architecture`, `retro`,
  `setup-matt-pocock-skills`, `teach`, `to-questionnaire`, `to-spec`, `to-tickets`,
  `triage`, `wait-what`, `wayfinder`). Type the skill's name; the model will not
  pick them on its own. The other 11 it may load when a task matches.
- **Run `/setup-matt-pocock-skills` once per project** before the skills that
  publish to an issue tracker (`to-tickets`, `to-spec`, `triage`, `wayfinder`).
- **`handoff` writes to the temporary directory** (`$TMPDIR`, else `/tmp`), not the
  workspace. The file is gone with the sandbox, so copy it out if the next session
  runs somewhere else.
- **`teach` treats the directory it is run in as a teaching workspace** and creates
  `MISSION.md`, `lessons/`, `reference/` and similar files there. Run it in a
  dedicated directory, not a code repository.

Update them with the vendoring script, then review the diff:

```bash
personal/scripts/vendor-pocock-skills --sha <full-40-char-commit>   # move the pin
personal/scripts/vendor-pocock-skills                               # re-vendor the pinned commit
personal/scripts/vendor-pocock-skills --check                       # fail on drift (needs network)
```

The script runs on the host, never in the sandbox. It refuses archive members
that are not regular text files, caps archive and file sizes, and fails if the
number of `code-review` references in any file differs from what it expects.

## Credit and licences

- **Matt Pocock**: the 27 skills above. MIT, Copyright (c) 2026 Matt Pocock.
- **Dex Horthy, HumanLayer**: the complete `show-me` skill is vendored at commit
  `4d69d20f6e9b57b4fcf0d501ccfb1be961f0f329`; the `pr` skill's menu of visuals is also
  adapted from it. MIT, Copyright (c) 2026 HumanLayer.
- **Cathryn Lavery**: Diagram Design, MIT, Copyright (c) 2025 Cathryn Lavery.
  The separate lock and local adaptations are described above.
- **Mine**: `paseo-first-mate` and the scripts in this directory, written with AI
  assistance (OpenCode, claude-sonnet-5.5). MIT, this repository.

All three third-party licences are shipped into the sandbox at `~/.agents/licenses/`, and
[`NOTICE`](NOTICE) has the full provenance. [`docs/vendored-skills.md`](docs/vendored-skills.md)
is for anyone maintaining the copies: the rule against hand-editing, the table of local
differences, and how to update. [`AGENTS.md`](AGENTS.md) is the short version for agents.

## Using the kit

Pin the ref to a full commit SHA and select the subdirectory with `&dir=`.
Never use `#ref=main`: a branch ref lets the host fetch different code at a
different time.

```bash
export ACQ_EXTRA_KIT_SOURCES="github.com/mogul/"

acq run opencode /path/to/project \
  --kit "git+https://github.com/mogul/agentic-coding-kits.git#ref=<full-sha>&dir=personal"
```

To apply it on every run, put the same ref in `ACQ_EXTRA_KITS`. Extra kits apply
after the built-ins, and acq resolves overlapping file paths last-wins; that
rule is confirmed in the sbx translator and not separately checked on msb.

Then ask the agent to coordinate an effort ("act as first mate for these
issues"). The skill tells it to copy `assets/` into the coordinator worktree's
git-ignored `tmp/` before using the scripts.

## What the helper scripts need

The detector is a Python 3 script and the wait loop is bash. They call the `gh`
and `paseo` CLIs when the agent runs them. This kit installs none of `python3`,
`gh`, or `paseo` and does not allow-list `api.github.com`; kits cannot declare
dependencies yet, so those must come from the sandbox image, its other kits, and
secret bindings. The wait loop also needs `flock` (util-linux) and keys its lock
on `PASEO_AGENT_ID`. Use `first-mate-wait.sh status` to see whether a loop is
running and who owns it. A missing tool is reported rather than hidden: the
detector prints an `ERROR` line naming the missing CLI, and the shell reports a
missing `python3`. The detector only reads GitHub and Paseo state; its only
writes are the state and watch files, and the directory that holds them,
`FIRST_MATE_DIR` (default `tmp`, resolved to an absolute path; running from inside
`tmp/` does not nest it).

## Updating the First Mate skill

It is a **one-time snapshot** of the author's working copy, not a synced copy;
see [`docs/decisions/0001`](docs/decisions/0001-ship-the-first-mate-skill-as-a-snapshot-kit.md).
To update it:

1. Replace `SKILL.md` and the two `assets/` files under
   `files/home/.agents/skills/paseo-first-mate/`.
2. Keep each file's mode in `spec.yaml` (`0644` for `SKILL.md`, `0755` for the
   scripts).
3. If you add or remove a file, add or remove its `files[]` record above the
   generated block. msb materializes only the listed records.
4. Run `scripts/verify`.
5. Recreate the sandbox. `acq kit apply` re-applies the spec to an existing
   sandbox, but a new kit commit is a new ref, so a fresh `acq run` is the
   reliable path.

## Verifying the kit

```bash
scripts/verify
```

The offline gate checks that the spec and `files/` agree, that the credit files and both
licences are shipped, the declared modes and
the scripts' executable bits, the First Mate skill's frontmatter and asset
references, that both helper scripts parse, that the detector runs against an
empty state directory, that every vendored file still matches the sha256 in its
lock file, that the renamed skill is consistent everywhere, that no
credential-shaped string is shipped, and `acq kit validate` when available.
`shellcheck` runs when installed. There is no live sandbox check: the kit only
drops files and starts one plugin installer that needs the separate paseo kit, so a live run would exercise acq and that kit rather than this one. The installer itself is exercised against a real Paseo daemon in an isolated home; see ADR 0003.

## Paseo relay

`caps.network.allow` lists `relay.paseo.sh` (port 443, TLS) so the Paseo daemon's
outbound relay connection can leave the sandbox, which lets a phone or the hosted app
reach the daemon with no inbound port. Paseo's
[security model](https://github.com/getpaseo/paseo/blob/main/public-docs/security.md)
makes the relay untrusted: traffic is end-to-end encrypted (Noise `NK`, `X25519`,
`ChaCha20-Poly1305`) against the daemon's own key, and the relay sees only IP
addresses, timing, message sizes and session IDs.

This only opens the perimeter. The relay is off in a new Paseo home until you enable
it (`paseo daemon pair --relay`, or `daemon.relay.enabled` in `config.json`), and the
kit does not enable it. Treat the pairing link like a password, and set a daemon
password if you bind the daemon to a network address. Reasoning:
[`docs/decisions/0007`](docs/decisions/0007-allow-paseo-relay-egress.md).

## Security notes

- **No secrets.** The skills and scripts reference credentials by variable name
  only, in prose. `scripts/verify` scans the payload for token and key shapes.
- **Instructions are executable influence.** A skill steers an agent that can
  run commands and push code. Everything is plain text you can read in this
  directory; review the diff before pinning a new SHA, especially after
  re-vendoring.
- **`github.com`, `api.github.com`, `release-assets.githubusercontent.com` and
  `registry.npmjs.org` are open to every agent in the sandbox.**
  `caps.network` is sandbox-wide, not scoped to the installer, so any agent or plugin
  there can also reach them (clones, gists, pushes, package fetches). The paseo kit
  already allows the npm registry.
- **`relay.paseo.sh` is open to every agent in the sandbox too.** It is an
  end-to-end encrypted rendezvous point operated by the Paseo project, not a general
  upload target, but any process in the sandbox can open a connection to it. See
  [Paseo relay](#paseo-relay).
- **Plugins are code, not text.** A listed plugin runs unsandboxed. Review a plugin's
  source at the exact commit before you add or move its pin, and check what it fetches
  and writes. Some plugins run commands at install: `better-paseo` declares
  `npm ci --omit=dev --ignore-scripts` and a build script, which execute with the daemon's privileges and the sandbox's
  registry access (npm lifecycle scripts of its dependencies included). Read a plugin's `paseo-plugin.json` `build` list as well as its code. The installer reaches only `github.com` and `registry.npmjs.org`
  (and whatever the daemon's own allow-list permits); the egress allow-list is the only network control, and the
  plugin runs inside it.
- **Agent-writable.** The files land under `/home/agent`, which the agent owns.
  They are a convenience payload, not a trust anchor.

## License

MIT — see the repository [`LICENSE`](../LICENSE). The vendored skills are
Copyright (c) 2026 Matt Pocock. `show-me` and the `pr` skill's adapted section are
Copyright (c) 2026 HumanLayer, both also MIT; the notices ship at
`files/home/.agents/licenses/`. See [`NOTICE`](NOTICE).
