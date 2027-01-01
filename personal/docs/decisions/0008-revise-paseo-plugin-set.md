---
title: "Revise the Paseo plugin set"
description: "Replace quote-notes, skills and beautiful-chat with eight other plugins, keep Mermaid and Emoji, and stay with add-only installs"
status: accepted
tier: 2
date: "2026-12-16"
last_updated: "2026-12-31"
decision_makers: ["Bret Mogilefsky"]
nist_controls: ["CM-2", "CM-3", "CM-7", "SA-15", "SR-3"]
impact_level: "Moderate"
ato_relevance: "no"
risk_treatment: "accept"
---

# Revise the Paseo plugin set

## Context and problem statement

[0003](0003-install-paseo-plugins-at-startup.md) installs a pinned list of Paseo plugins at sandbox startup. The author's preferred set has changed. Several of the new plugins run code in the daemon, so each one needs a source review at its pin.

## Decision

1. **Keep** `mermaid` (moved from 0.5.0 to 0.6.0) and `emoji` (same pin) and `agent-office` (moved from 0.2.0 to 0.4.0).
2. **Add** `lobby`, `a2ui`, `better-paseo`, `paseo-custom-title`, `skill-hub` and `tree-sidebar`, each at the default-branch head on 2026-12-16, pinned to the full 40-hex commit.
3. **Remove** `quote-notes`, `skills` and `beautiful-chat` from the list.
4. **Installs stay add-only.** The installer never uninstalls, so sandboxes that already have a removed plugin keep it until someone runs `paseo plugin remove <id>`. An uninstall step would be a new destructive behaviour that the author declined.
5. **No `caps.network` change.** Every new plugin's install and lockfile resolve from `github.com` and `registry.npmjs.org`, both already allowed.

## Review findings (at the pinned commits)

| Plugin | Install-time commands | Server-side effects |
| --- | --- | --- |
| `lobby` | none | none (client-only) |
| `a2ui` | none | agent hooks; no subprocess or network |
| `better-paseo` | `npm ci --omit=dev --ignore-scripts`, `node scripts/build-client.mjs --install` (all packages from `registry.npmjs.org`) | reads under the home directory, writes small state files, can open editors; link-title hover fetches and update/agent-version checks contact external hosts (checks on by default), translation runs only on request, Google site icons are off by default |
| `paseo-custom-title` | none | runs the local `paseo` CLI (or the host SDK when available) to rename agents and optionally the active Tab |
| `skill-hub` | none (config seeded by the installer, see Consequences) | runs `git`; creates and removes symlinks in the configured skill directories (`~/.agents/skills`, `~/.claude/skills` by default) |
| `tree-sidebar` | none | runs `git`; reads local Claude Code output while the task panel is open; local WebSocket to the daemon |

## Update 2026-12-31: plugin pin review

Three pins moved after source review of the new commits:

- `better-paseo` 1.9.0 (`9840031dc056117aab7be56f9602324e66cf1fcd`) to 1.12.0
  (`f0475c80e9918bf095b92a8501732637e4d2f514`). The manifest build steps are unchanged
  and all 400 lockfile packages still resolve only from `registry.npmjs.org`. Its
  Paseo floor rises from 0.17.0 to 0.20.0. New source covers image attachments,
  locale packs, tasks board details, link previews and update checks; no new install
  command or egress allow-list entry is needed, and external-host features are
  documented in the README.
- `paseo-custom-title` remains package version 0.3.0, moved from
  `0582c1e4439704d5f54bf07f6d0040156161b491` to the released tag target
  `6bf05d526ef00d0c9f7d0d493473d8937f0b76b7` (`v0.3.0`). The code diff since the
  previous pin is documentation and lockfile metadata only; the Paseo floor remains
  0.16.0.
- `tree-sidebar` 0.18.2 (`72bb990704ac5e3b0668869ae9439228455a3a77`) to 0.23.0
  (`0000bc3f666e73187663d69f03bd421bc702495a`). The Paseo floor remains 0.21.0. It
  adds workspace pinning, tabs, filter/sort and archive controls; server code still
  uses local `git` and the daemon WebSocket, with no build commands or external
  network.

The other six plugin pins were left unchanged. `scripts/verify` confirms every
plugin remains pinned.

## Consequences

- **Version floors rise.** Tree Sidebar needs Paseo 0.21.0 or later; Better Paseo, Skill Hub and A2UI need 0.17.x. An older daemon refuses the plugin and installs the rest.
- **Skill Hub is seeded with two sources.** Skill Hub lists only local directories (no URL, ref or pin), so the installer clones a GitHub source itself and then lists the directory. Just before installing Skill Hub it writes `~/.config/paseo-skill-hub/config.json` (only if absent) with the default targets (`~/.agents/skills`, `~/.claude/skills`) and these sources: `~/.agentic-coding-playbook/skills`, and `GSA-TTS/agentic-coding-patterns` at `bd7ec3aa01baa18aec4cbe751018a22fa8fb74c9` (CC0-1.0), cloned shallow with a sparse checkout of `.agents/skills` into `~/.local/share/skill-sources/`. Listing a source creates no links. Skill Hub's scan over a copy of both found 42 skills, no duplicate folder names, no clash with the kit's vendored skills, and deployed each as a flat link, so the patterns repo's nesting (18 of its 30 skills sit one folder down) never reaches an agent. Agent skill directories are kept flat because the Agent Skills specification defines a skill as one directory and says nothing about nesting.
- **`clone_skill_source` is new install-time code.** It follows `install_plugin`'s rules: `owner/repo` plus a full 40-hex SHA, relative path only, names limited to `[A-Za-z0-9_.-]`, no change to an existing checkout, three attempts, never fails the sandbox. It uses `git` over HTTPS to `github.com`, already allowed. It runs no code from the clone. `scripts/verify` checks that each call is pinned. A skill is instructions an agent will follow, so review a source at its pin as you would a plugin.
- **Agent Lobby and Agent Office overlap.** Both are kept deliberately.
- **Better Paseo and Mermaid may conflict** over reply markdown. Better Paseo's "Plugin markdown for replies" setting is the likely switch; this is untested.
- **Pins to the default branch head are a snapshot.** They do not track upstream; each move needs a new review.
