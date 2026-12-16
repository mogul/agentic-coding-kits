---
title: "Revise the Paseo plugin set"
description: "Replace quote-notes, skills and beautiful-chat with eight other plugins, keep Mermaid and Emoji, and stay with add-only installs"
status: accepted
tier: 2
date: "2026-12-16"
last_updated: "2026-12-16"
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
| `better-paseo` | `npm ci --omit=dev --ignore-scripts`, `node scripts/build-client.mjs --install` (all packages from `registry.npmjs.org`) | reads under the home directory, writes small state files, can open editors; optional translation and link-title features send text to third-party hosts only when enabled |
| `paseo-custom-title` | none | runs the local `paseo` CLI to rename agents |
| `skill-hub` | none (config seeded by the installer, see Consequences) | runs `git`; creates and removes symlinks in the configured skill directories (`~/.agents/skills`, `~/.claude/skills` by default) |
| `tree-sidebar` | none | runs `git`; local WebSocket to the daemon |

## Consequences

- **Version floors rise.** Tree Sidebar needs Paseo 0.21.0 or later; Better Paseo, Skill Hub and A2UI need 0.17.x. An older daemon refuses the plugin and installs the rest.
- **Skill Hub is seeded with two sources.** Skill Hub lists only local directories (no URL, ref or pin), so the installer clones a GitHub source itself and then lists the directory. Just before installing Skill Hub it writes `~/.config/paseo-skill-hub/config.json` (only if absent) with the default targets (`~/.agents/skills`, `~/.claude/skills`) and these sources: `~/.agentic-coding-playbook/skills`, and `GSA-TTS/agentic-coding-patterns` at `bd7ec3aa01baa18aec4cbe751018a22fa8fb74c9` (CC0-1.0), cloned shallow with a sparse checkout of `.agents/skills` into `~/.local/share/skill-sources/`. Listing a source creates no links. Skill Hub's scan over a copy of both found 42 skills, no duplicate folder names, no clash with the kit's vendored skills, and deployed each as a flat link, so the patterns repo's nesting (18 of its 30 skills sit one folder down) never reaches an agent. Agent skill directories are kept flat because the Agent Skills specification defines a skill as one directory and says nothing about nesting.
- **`clone_skill_source` is new install-time code.** It follows `install_plugin`'s rules: `owner/repo` plus a full 40-hex SHA, relative path only, names limited to `[A-Za-z0-9_.-]`, no change to an existing checkout, three attempts, never fails the sandbox. It uses `git` over HTTPS to `github.com`, already allowed. It runs no code from the clone. `scripts/verify` checks that each call is pinned. A skill is instructions an agent will follow, so review a source at its pin as you would a plugin.
- **Agent Lobby and Agent Office overlap.** Both are kept deliberately.
- **Better Paseo and Mermaid may conflict** over reply markdown. Better Paseo's "Plugin markdown for replies" setting is the likely switch; this is untested.
- **Pins to the default branch head are a snapshot.** They do not track upstream; each move needs a new review.
