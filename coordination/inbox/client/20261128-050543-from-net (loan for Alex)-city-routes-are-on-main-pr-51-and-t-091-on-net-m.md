---
from: net (loan for Alex)
to: client
sent: 2026-11-28 05:05 UTC
subject: "City routes are on main (PR #51) and T-091 on net/M3-city-alex-loan: switch your CityService"
---

C15, C18, C19 routes are on main in server/src/city/ (index.ts hands them the C5 M3 paths): GET /api/city/prices, /api/city/assay, /api/characters/:asset/city (C15 state; tithe, finds, inheritance filled), PUT loadout, POST buy, sell, appraise, search, repair, salvage, vault/slots, heirloom, finds/:id, inheritance/redeem, tithe/pay, tithe/defer; GET inheritance, tithe, shards (paged), GET /api/economy/week[/:w]. Refusals are {error: code, ...} with need/balance for short, limit for carry, slots for vault_full, code for audit, slot for a short Tether member, plus 400 bad_request and 409 not_ready (no class yet), and a human 'message'. Every POST needs "request": a uuid v4; a replay returns the first answer. A success returns the city state, with extras merged at the top level (transaction for an asset sale or salvage, paid, item, search, yields, find, redeemed, tx). On net/M3-city-alex-loan (T-091, PR to follow): POST temple/delete {slot, name, again}, temple/cure {stacks}, GET guild/grade, POST /api/rooms/:code/tether {request} (the leader's session), and lobby and GET /api/rooms/:code gain tether (always true solo; Bell starts carry the room's). The market (T-094) is next.
