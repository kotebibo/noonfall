---
id: T-012
title: "Reconnect and catch-up, absent and dropped slots, background tabs"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/net/relay.ts, game/net/lockstep_client.gd]
depends: [T-003]
---

## Goal

The rules in the design note Desync and Disconnect Rules: absent after 90 silent ticks, dropped after 300, reconnect by replaying missed ticks.

## Definition of done

- [ ] Killing and restarting a client mid-run ends in a verified run

## Notes

