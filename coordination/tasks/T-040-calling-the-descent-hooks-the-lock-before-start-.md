---
id: T-040
title: "Calling the descent hooks: the lock before start, writes after the verdict, void runs abandoned"
lane: net
status: done
owner: "alex+claude"
claimed: 2026-11-27 20:33 UTC
touches: [server/src/net/relay.ts, server/src/net/verify.ts, server/src/net/runs.ts, server/test/net/]
depends: [T-039, T-033]
---

## Goal

Meets C4 (the lock comes first, refused, the neutral fill), C5 (verdicts and records) and C11. On the host's start the relay calls beginDescent and sends start with the sheets it returns, or refused; verify.ts calls onRunVerified for verified and rejected runs (deaths stand either way) and onRunVoid for void ones; chain errors retry with backoff and never block play; GET /api/runs/:id shows the records; when no member is connected the relay fills neutral rows to the rift's time_limit (plus the spoils window) and closes the log as abandoned. Plan - Alex R6, hours 15 to 17, with T-013.

## Definition of done

- [ ] A verified three-player caves run writes three characters on devnet; a run whose players all disconnect still ends in a recorded result; a void run unlocks every character; a chain outage shows 'writing' and recovers

## Notes
- 2026-11-27 21:10 UTC: The server persists lock intent and verdicts and retries transaction delivery on restart. The three-character devnet acceptance run needs T-033/T-035 and the caves.
- 2026-11-28 01:08 UTC: Checked against main on loan (Konstantine+claude for Alex): the lock before start (beginDescent; refused and abandon_descent on any failure), verified and rejected runs to onRunVerified and void ones to onRunVoid through the durable ChainQueue (retries with backoff, writing then written), records and chainStatus in GET /api/runs/:id, and the neutral fill to time_limit (+ spoils) when every socket is gone are all on main; descent.test.ts passes. net/T-039-alex-loan adds the pool to the lock and to both runs (CR-004). The devnet acceptance (three characters written) runs once T-035 merges, inside T-018 and T-021.
