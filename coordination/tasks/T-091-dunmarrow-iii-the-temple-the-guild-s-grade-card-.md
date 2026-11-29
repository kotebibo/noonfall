---
id: T-091
title: "Dunmarrow III: the temple, the Guild's grade card, the Tether scroll and the party board in the Guild"
lane: net
status: done
owner: "Konstantine+claude (loan for Alex)"
claimed: 2026-11-28 04:59 UTC
touches: [server/src/city/temple.ts, server/src/city/guild.ts, server/src/net/rooms.ts, server/test/city/]
depends: [T-088, T-062]
---

## Goal

Meets C15. The temple: essence deletion at 50,000 x 2^(n − 1), asking twice for a warden essence of grade 5 or better and refusing a floor-lord essence, written on chain by the hook deleteEssence (T-098); curse cure at 300 a stack and lifting a lasting mark at 2,000. The Guild: soul grade = (2 x sum + n) ÷ (2n) from the character's essences, and the grade card; the party board moves to the Guild, and the Tether becomes a 1,500-shard scroll per party per Bell split equally (the leader pays the odd shards), so untethered members draw their own starts (C12 start labels).

## Definition of done

- [x] A deletion debits the ledger and changes the character on chain; a cured curse is gone from the next sheet (server/test/city/temple.test.ts against the deleteEssence and cureCurses hooks; the chain write and the next sheet are chain T-098's)
- [x] A Tethered and an untethered party start as the notes say (board.test.ts and bell.test.ts: start tether, the header's Tethered flag; the starts themselves are the sim's, accepted since T-049)

## Notes

Milestone M3. Design: City Facilities, Essence Deletion and Exchange, Guild and Delver Grades, Parties and Tether.

## Work log

- 2026-11-28 (Konstantine+claude, loan for Alex): server/src/city/temple.ts (deletion at 50,000 x 2^deletions x the
  modifier, the typed name, the second ask for a warden essence of grade 5 or better, a floor lord's refused, the debit
  reversed and 502 chain when deleteEssence refuses; the cure at 300 a stack through cureCurses), guild.ts (the grade card:
  soul grade (2 x sum + n) / (2n), a floor lord counting 1, 9 with none; in M3 the Guild grade is the soul grade and no
  exam is passed; POST /api/rooms/:code/tether: 1,500 / n from each member, the leader paying any remainder, sink tether,
  refused for a solo room, a started or Tethered one, a member, and a short member with its slot). rooms.ts and relay.ts:
  the room's Tether kept with the lobby, `lobby` and GET /api/rooms/:code carry tether (always true solo), a Bell start's
  tether is the room's, the run record and the verifier check the header's Tethered flag against it. nextSeeds in start
  and next_seeds in the config came with PR #47 (47b8d6d). Server 401/401 (+1 skipped).
- Not built: the 2,000-shard lifting of a lasting mark (no route in C15; ask the lead if it belongs to M3). A member who
  joins after the Tether rides on it unpaid.
- Waits on: chain T-098 (deleteEssence, cureCurses, deletions and curses in the view).
- 2026-11-28 05:05 UTC: temple, grade card, the Tether and untethered starts; server 401/401
- 2026-11-28 19:22 UTC: Review sweep (lead): code on main (PR #51, #52); every definition-of-done box is checked and covered by the server suite. Its 'waits on' items are other lanes' open tasks (sim's are merged; chain T-095 to T-099).
- Review sweep (lead): the lasting mark's 2,000-shard lift is not in M3; it is net T-128's (the temple's lift).
