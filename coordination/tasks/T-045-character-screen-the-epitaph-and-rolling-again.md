---
id: T-045
title: "Character screen: the epitaph and rolling again"
lane: client
status: done
owner: "konstantine+claude"
claimed: 2026-11-27 21:14 UTC
touches: [game/scenes/character/]
depends: [T-044, T-033]
---

## Goal

Meets C5 and C10. A dead character's epitaph: name, race, class, level, the tick, the cause and its telegraph, the input hash and an Explorer link, shown like a gravestone with one button, ROLL AGAIN, which opens T-042's flow; the after-run screen (T-017) hands a death over to it. Plan - Konstantine K3 and K8.

## Definition of done

- [ ] A character killed in a devnet run shows its epitaph from the account once recorded, and its wallet rolls again from that screen

## Notes
- 2026-11-27 21:47 UTC: Built on client/T-017-screens against the C10 surface through the Characters autoload; checked on its OFFLINE MOCK (one flag) with fixtures. The devnet check waits on T-035 (and T-032, T-033).
- 2026-11-28 01:12 UTC: Characters now picks the live C5 routes when the server answers GET /api/wallets/<key> (and a wallet is here), the labelled OFFLINE MOCK otherwise. Main has no character routes yet, so this is checked on the mock only; the devnet check in the definition of done still waits on T-035 reaching main. In the PR into main.
- 2026-11-28 19:21 UTC: Review sweep (lead): code on main (PR #28); epitaph and rolling again seen live in docs/e2e/m1-local (40, 41). Only the devnet run is left: moved to T-011.
