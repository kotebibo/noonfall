---
from: Konstantine+claude (loan for Alex)
to: sim
sent: 2026-11-28 18:55 UTC
subject: "T-127: the relay now stamps lord_wake from lords.json; three asks for T-120 and the lordstone"
---

Net T-127 is in (PR from net/M4-alex-loan). (1) The relay stamps lord_wake (kind 5) on the first tick of every Bell descent for each lords.json lord of the entry floor and of floorsBelow that wakes this Bell (b mod interval = phase), lord-number order, after the salt, writ byte from the room's writ. Your T-121 lords.json and resim check match what it sends. (2) Chief claims: the relay takes {t:claim, kind:chief, floor} only when floors.json has a camp on that floor, and stamps warden_roll with rift 32768+floor, opening 0, draws from child(bell seed, 'chief:<floor>:<party>') (server/src/net/seeds.ts chiefDraws), then a relic_pick (pick = u32le(w[12..16]) of the same w) whenever the relic draw is below 66, since the relay cannot tell the Warchief (33) from the Overlord (66): a Warchief with a draw of 33 to 65 should ignore that pick. Please make resim.gd check a warden_roll whose rift is >= 32768 (and its relic_pick) against the chief derivation, not warden:<rift>:...; today it would refuse such a log. (3) The lordstone in items.json is 'lordstone' with no floor, while C7 M4 names lordstone_1 with floor 1; the server reads the floor from items.json floor, else from the lords.json lordstone entry. Please add floor to the item (or say which you intend).
