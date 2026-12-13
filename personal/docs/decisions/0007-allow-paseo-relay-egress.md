---
title: "Allow egress to the Paseo relay"
description: "Add relay.paseo.sh to the personal kit's network allow-list so the Paseo daemon's outbound encrypted relay connection works from the sandbox"
status: accepted
tier: 2
date: "2026-12-13"
last_updated: "2026-12-13"
decision_makers: ["Bret Mogilefsky"]
nist_controls: ["SC-7", "SC-8", "SC-13", "CM-7"]
impact_level: "Moderate"
ato_relevance: "no"
risk_treatment: "accept"
---

# Allow egress to the Paseo relay

## Context and problem statement

The Paseo daemon runs in the sandbox (started by the separate `paseo` kit). Phones and
the hosted app reach it through Paseo's relay: the daemon connects *outbound* to
`relay.paseo.sh:443` over TLS and clients meet it there, so no inbound port is needed.
Every acq network tier is deny-by-default, so with only `github.com`,
`api.github.com`, `release-assets.githubusercontent.com` and `registry.npmjs.org`
allowed, the daemon cannot open that connection and pairing through the relay fails.

Source: [Paseo security model](https://github.com/getpaseo/paseo/blob/main/public-docs/security.md).
The default endpoint, `relay.paseo.sh:443`, is `DEFAULT_RELAY_ENDPOINT` in
`getpaseo/paseo` (`packages/protocol/src/daemon-endpoints.ts`).

## Decision outcome

1. **Add `relay.paseo.sh` to `caps.network.allow`.** Hostnames default to port 443, which
   is the relay's port. No other host is added. The hosted app (`app.paseo.sh`) is
   loaded by the user's browser or phone, not by the sandbox, so it needs no entry.
2. **This kit opens the perimeter and nothing else.** It does not enable the relay,
   generate a pairing link, or write Paseo configuration. The relay is off in a new
   Paseo home (`daemon.relay.enabled: false`) until the user enables it with
   `paseo daemon pair --relay` or in `config.json`.
3. **`scripts/verify` section 3d3** fails if `relay.paseo.sh` leaves the allow-list.

## Why this is acceptable

Paseo designs the relay to be untrusted. The daemon keeps a persistent Curve25519
keypair, clients run a Noise `NK` handshake bound to its public key (`X25519`,
`ChaCha20-Poly1305`, `SHA-256`), and the daemon ignores commands until the handshake
completes. The relay sees IP addresses, timing, message sizes, session IDs and the
public handshake frames. It cannot read, forge, modify or replay traffic. Protected
Noise handshakes are required by default (`daemon.relay.requireProtectedSecurity: true`).
If a daemon password is set, clients send it inside the encrypted channel.

## Consequences and limitations

- `caps.network` is sandbox-wide, so every process in the sandbox can reach
  `relay.paseo.sh`, not only the daemon. It is a connection rendezvous point rather than
  a general upload target, but the egress is a possible, low-bandwidth exfiltration path
  for a hostile process. Accepted for a personal kit; do not apply it where egress must
  be limited to source hosts.
- The pairing link (`https://app.paseo.sh/#offer=...`) carries the daemon's public key
  and is the trust anchor. Treat it like a password. Set a daemon password if the daemon
  is bound beyond localhost.
- A self-hosted relay (`PASEO_RELAY_ENDPOINT`) needs its own allow-list entry; this
  decision covers only the official endpoint.
- Not tested: a live `acq run` with the paseo kit and an actual relay pairing. Only the
  spec, the verify check, and the documentation were checked offline.

## Verification and rollback

Run `personal/scripts/verify` and `python3 scripts/run-kit-tests.py personal`. Roll back
by removing `relay.paseo.sh` from `spec.yaml`, plus the README section, the `verify`
section 3d3, and this record. The record was AI-authored and was accepted by its
decision maker after human review.
