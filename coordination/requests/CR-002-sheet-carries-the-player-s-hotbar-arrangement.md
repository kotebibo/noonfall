---
id: CR-002
title: "Sheet carries the player's hotbar arrangement"
from: client
contract: C9
status: open
opened: 2026-11-27 23:15 UTC
---

## What should change

Controls and Feel decides the bar is part of the loadout and rearranged only in the city or lobby, but C9 has no field for it, so the sim always binds in absorption order. Proposal: add an optional key bar: an array of up to 6 essence slot numbers (0 to 10), in place order (Q, E, C, then page 2), each slot at most once; absent means the current rule (lowest empty place, absorption order). It is part of the canonical sheet, so the sheet hash pins it and the re-run binds the same keys. Stored by the server with the character (off chain, set from the character screen between descents); no Character account change. Owners to agree: sim (Delver.from_sheet builds bar from it), chain (sheetOf adds it from the server store), client (the arrangement UI on the character screen, milestone 2).

## Why

TODO

## Acknowledged by (tick your lane when your side is ready)

- [x] sim: Sheet.check accepts the optional bar (filled slots, at most 6, each once) and Delver binds it, then the unlisted essences in slot order. A rainbow slot binds all its actives to the next places (Hoarfang takes two). No sim version change: sheets without a bar behave as before.
- [x] net (on loan for Alex: no net change. The server treats a sheet as opaque canonical JSON: sheetHash, the `start` party and the sheets file carry an optional `bar` array of integers unchanged)
- [ ] chain

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
