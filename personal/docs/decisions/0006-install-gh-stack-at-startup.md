---
title: "Install gh stack and its skill at sandbox startup"
description: "Pin and digest-check the gh stack extension and its agent skill in the personal kit, so the first-mate skill has its stacking tools"
status: draft
tier: 2
date: "2026-12-04"
last_updated: "2026-12-04"
decision_makers: ["Bret Mogilefsky"]
nist_controls: ["CM-3", "CM-7", "SA-11", "SR-3"]
impact_level: "Moderate"
ato_relevance: "no"
risk_treatment: "mitigate"
---

# Install gh stack and its skill at sandbox startup

## Context and problem statement

The `paseo-first-mate` skill stacks and merges dependent pull requests with `gh stack`
and the `gh-stack` agent skill. Neither was present in a new sandbox, so the coordinator
stopped to install them in every sandbox, and the skill did not list them as
prerequisites. Both are a binary and a skill from `github/gh-stack`, fetched over the
network.

## Decision outcome

1. **A startup step installs both.** `~/gh-stack-install.sh` runs in the background at
   sandbox start, beside the Paseo plugin installer. It runs
   `gh extension install github/gh-stack --pin v0.3.0` and
   `gh skill install github/gh-stack gh-stack --pin <commit> --agent universal --scope user`.
   Both are skipped when already present. It always exits 0, retries each install three
   times, takes a run lock, and logs to `~/.local/state/paseo/gh-stack.log`.
2. **Everything is pinned, and the binary is verified.** The skill is pinned to the full
   commit that tag `v0.3.0` points at. `gh` does not verify a downloaded extension
   binary, so the script compares its sha256 with a digest recorded in the script, taken
   from the release's published asset digests, and runs `gh extension remove` on a
   mismatch. Digests are recorded for Linux amd64 and arm64; other platforms install
   nothing and log why. `scripts/verify` section 3d2 fails on an unpinned install, a
   missing digest, or a missing removal path.
3. **It does not install or upgrade `gh`.** `gh skill` first shipped in 2.90.0. When `gh`
   is missing or older, the script logs it and stops. Upgrading `gh` needs root or an
   unpinned download, so the first-mate skill's Prerequisites section carries the
   procedure (package manager, or a release tarball checked against its checksums file).
4. **Egress.** `gh extension install` and `gh skill install` reach `api.github.com`,
   `github.com`, and `release-assets.githubusercontent.com` (observed with `GH_DEBUG=api`
   on gh 2.102.1). The last two are added to `caps.network.allow` with `api.github.com`.
   `caps.network` is sandbox-wide.
5. **Moving a pin** means changing the tag, the commit, and both digests together, then
   reading the new skill. The skill's text steers the agent, so review its diff.

## Consequences and limitations

- The kit adds two egress hosts and a second short background process at startup.
- Digests are not verified against anything the kit controls beyond the release's own
  published values, which share a trust root with the binary. They catch corruption and
  a changed asset, not a compromised release.
- The skill's metadata records the pin, but `gh skill` does not verify content hashes.
- Not tested: a real `acq run` on msb or sbx, macOS (no pinned digest), a proxy that
  inspects HTTPS, and the extension at `gh` versions other than 2.102.1.

## Verification and rollback

`scripts/test-gh-stack-install.py` runs the shipped script against a fake `gh` (13 tests,
including the digest-mismatch removal, idempotence, the version gate, failed installs,
and the run lock). The real `gh extension install` and `gh skill install` were run once
with an isolated `HOME` to confirm the commands, flags, digest, and hosts. Run
`personal/scripts/verify` and `python3 scripts/run-kit-tests.py personal`. Roll back by
reverting this decision, the script, its test, the spec records, and the `verify` section.
The record is AI-authored and remains draft pending human review.
