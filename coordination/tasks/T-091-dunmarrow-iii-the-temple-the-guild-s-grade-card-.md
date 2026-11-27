---
id: T-091
title: "Dunmarrow III: the temple, the Guild's grade card, the Tether scroll and the party board in the Guild"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/temple.ts, server/src/city/guild.ts, server/src/net/rooms.ts, server/test/city/]
depends: [T-088, T-062]
---

## Goal

Meets C15. The temple: essence deletion at 50,000 x 2^(n − 1), asking twice for a warden essence of grade 5 or better and refusing a floor-lord essence, written on chain by the hook deleteEssence (T-098); curse cure at 300 a stack and lifting a lasting mark at 2,000. The Guild: soul grade = (2 x sum + n) ÷ (2n) from the character's essences, and the grade card; the party board moves to the Guild, and the Tether becomes a 1,500-shard scroll per party per Bell split equally (the leader pays the odd shards), so untethered members draw their own starts (C12 start labels).

## Definition of done

- [ ] A deletion debits the ledger and changes the character on chain; a cured curse is gone from the next sheet
- [ ] A Tethered and an untethered party start as the notes say

## Notes

Milestone M3. Design: City Facilities, Essence Deletion and Exchange, Guild and Delver Grades, Parties and Tether.
