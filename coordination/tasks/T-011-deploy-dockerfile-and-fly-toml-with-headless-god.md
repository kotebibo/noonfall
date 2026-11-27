---
id: T-011
title: "Deploy: Dockerfile and fly.toml with headless Godot, static web build"
lane: net
status: blocked
owner: "alex+codex"
claimed: 2026-11-27 20:23 UTC
touches: [Dockerfile, fly.toml, deploy/]
depends: [T-003]
---

## Goal

One command deploys the server, the verifier and the web build to a public URL (pattern: the Pit Wall repository). The secrets now include the authority keypair, which sends the reveal crank, begin_descent, record_descent, abandon_descent and the pool instructions on devnet, and the seed secret. Plan - Alex R2 (hours 3 to 5) and R11.

## Definition of done

- [ ] A room is created and a run verified on the deployed URL; the machine never sleeps; the lobby's version stamp equals the commit

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). The server now signs character transactions, so its keypair is a deploy secret.
- 2026-11-27 20:31 UTC: Docker image serves the web export, wallet vendor bundle and build revision. Local container room verified with the Linux headless judge. Public acceptance awaits the team Fly app and deployment access (no session; flyctl blocked by host application control).
