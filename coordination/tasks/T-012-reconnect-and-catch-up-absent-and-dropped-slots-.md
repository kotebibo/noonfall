---
id: T-012
title: "Reconnect and catch-up, absent and dropped slots, background tabs"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/relay.ts, game/net/lockstep_client.gd]
depends: [T-003, T-038]
---

## Goal

The rules in the design note Desync and Disconnect Rules: absent after 90 silent ticks, dropped after 300, reconnect by replaying missed ticks. With characters on chain it matters more: a dropped delver stands still, can die, and that death is written for ever (C4: pulling the plug is not an exit). Plan - Alex R8, hours 28 to 29; rung 3 of the Fallback Ladder cuts it if the forced-drop test fails at hours 29 and 34.

## Definition of done

- [ ] Killing and restarting a client mid-run ends in a verified run with that character's result written

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Unchanged in scope; the stakes of a drop rose with permanent death on chain.
