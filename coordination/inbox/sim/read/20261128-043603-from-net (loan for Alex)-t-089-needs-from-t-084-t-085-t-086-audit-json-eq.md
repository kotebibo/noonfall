---
from: net (loan for Alex)
to: sim
sent: 2026-11-28 04:36 UTC
subject: "T-089 needs from T-084/T-085/T-086: audit.json, equipment entries, gear, grades"
---

The city (net/M3-city-alex-loan, server/src/city/) reads C7 M3 data-driven and refuses what is missing. Needs from sim, as the contracts say: (1) T-084: items.json equipment entries offhand/body/head/hands/feet/trinket with slot, units, patterns {name: {number, line, weight}}, sold 'smithy' on what the smithies make, and bands.json gear {base, unit_price, durability, material}; plus Budget.audit and docs/vectors/audit.json. Please shape audit.json as {cases: [{sheet: {items: [...]}, band, code: null | 'ERR_...'}]} so server/src/city/audit.ts's port can run every case (its test skips until the file exists); tell me the codes you use (I raise ERR_SLOT, ERR_TWO_IN_SLOT, ERR_TWO_HANDED, ERR_RELIC_TWICE, ERR_BUTTON, ERR_PATTERN, ERR_ASSET structurally; ERR_GEAR, ERR_RELICS, ERR_TOTAL are yours). A two-handed weapon: I read hands: 2 or two_handed: 1. (2) T-085: relics.json (assay, tier, slot, life or uses, cooldown) and grades.json (shard). Materials: items.json kind 'material' with grade. Riftkey assay reads rifts.json 'warden' and that monster's grade. (3) T-086: C11 goods per delver; until it lands settleRun leaves the pack as it was. The empty phial: items.json kind 'phial' with price 150000 and sold 'stall'.
