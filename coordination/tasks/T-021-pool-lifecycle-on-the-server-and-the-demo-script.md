---
id: T-021
title: "Demo scripts: a stock of level-2 bot characters, funding, rival parties and reset"
lane: chain
status: review
owner: "nutsa"
claimed: 2026-11-28 21:39 UTC
touches: [server/scripts/]
depends: [T-018]
---

## Goal

Meets C5 and C6. demo-bots.ts keeps at least 12 living level-2 bot characters (funded keypairs that roll, are revealed, choose a class and play one verified Lantern Caves descent with the pilot bot of T-041), because a fresh character cannot enter a band I pool; demo-fund.ts; demo-parties.ts --party-size 3 --entry 50000000 --closes-in 1035 creates the pool, stakes three bot parties from the stock and starts their runs; demo-reset.ts. Nothing bypasses the relay, the re-run or record_descent. The pool lifecycle half moved to T-018. Plan - Nutsa P9, hours 32 to 34.

## Definition of done

- [x] One command leaves a pool with four parties (three bot parties from the stock) that settles and pays; dead bot characters are replaced on the next stock run

## Notes

- 2026-11-27 19:21 UTC: Rewritten by the lead for the change order of 2026-11-27 (SPEC cut; levelling and setup are the core; characters on chain from the roll; contracts C1, C3 to C8 amended and C9 to C11 added). Old title: Pool lifecycle on the server and the demo script with rival parties. Bots now need characters that earned level 2; the lifecycle half went to T-018.
- 2026-11-28 02:21 UTC: Konstantine+claude (loan for Nutsa), chain/T-021-demo-scripts, PR into chain/T-035-server-hooks. server/scripts/demo-fund.ts, demo-bots.ts, demo-parties.ts, demo-reset.ts and the shared server/scripts/demo/ (stock, world, flow, godot, cli). They run the server in-process on --fake (kept in <dir>/fake-chain.json) or --url <local validator> --authority <keypair>, and net's bot_client.gd plays every slot (the first with --create). On the fake, for real: demo-bots took three fresh characters through a full verified Lantern Caves run to level 2. demo-parties seated and staked one party of three, played the Rimehollow (a wipe at tick 12,373, verified and written) and refunded and closed the pool (paid + rake = stakes). The DoD's four-party pool with a clear needs nine ready bots and a pilot that beats Hoarfang, and that has not been run. Not run on a validator: none may run on this PC now. Also on the branch: the server builders for chain/m1-program-finish (class gate, T-022, T-036, T-037 accounts). Tests: server/test/chain/demo.test.ts (8) and builds.test.ts (6).
- 2026-11-28 03:00 UTC: Konstantine+claude (integration for Nutsa): scripts on main with PR #27 (c13796f, via PR #35); server 284/284 on main. Stays in review: the DoD's four-party pool with a clear has not been run (it needs nine ready bots and a pilot that beats Hoarfang), and nothing has run on a validator.
- 2026-11-28 19:22 UTC: Review sweep (lead): built on loan by Konstantine+claude; open for Nutsa: one demo-parties run with four parties (nine ready bots from the stock) that clears the Rimehollow and pays, on --fake (T-029's pilot now clears 10/10 at patience 0), and dead bots replaced on the next stock run. The validator or devnet run goes with the deploy (T-011).
- 2026-11-28 21:46 UTC: nutsa found a demo reset race on a real local validator: the recovery queue can release a lock before reset sends its abandon instruction, producing NotInDescent. The reset now continues after that refusal and counts only its own successful abandons. The regression failed before the fix and passed after it. The first local rehearsal recorded five verified descents and recovered six eligible characters after an ECONNRESET. The four-party clear and settlement are being retried from the preserved stock.
- 2026-11-28 22:01 UTC: nutsa ran a real loopback validator rehearsal on be3eecd (simulation 48). Twelve bots levelled and staked in four parties of three. GADU and LUJN killed Hoarfang, but both clears were rejected for an idle member. The archived logs show connected slots sent 900 or more neutral ticks through the 900-tick spoils window. Every descent was written. The pool refunded 600,000,000 lamports across 12 wallets, closed, and a retry paid nobody. A ranked clear and prize payout remain open.
- 2026-11-29 (lead, re-split for parallel work): Stays with Nutsa as it is (she is mid-way), although server/scripts/ is the net lane's from today: an agreed exception. Later script work follows the new split (net). T-041 (net) and T-028 (sim) are done; it joins at T-183.
- 2026-11-29 03:44 UTC: SIM_VERSION 55 on main a104d26b, fresh isolated in-memory rehearsal: 12 trained bots, dead bots replaced, four parties staked 600000000 lamports. The natural Hoarfang clears in ABPY (12196 clear ticks) and YASC (12571) passed verification and were posted. ABPY's three wallets received 180000000 each and the treasury received 60000000; every wallet and treasury delta matched and the pool closed exactly. Retrying settlement sent zero transactions and changed no accounts. The real Windows loopback validator was blocked by 1314; live acceptance and Devnet signatures remain T-183/T-011.
- 2026-11-29 06:03 UTC: Fake-chain evidence remains verified in #134. Agave 4.1.2 log mode avoids the Windows log-link error, but native Windows fails the genesis archive check on fresh ledgers inside and outside the sandbox. Use laptop Linux or WSL for the T-183 ranked and Bell gates. The Devnet target is absent and first initialization is blocked on CR-012, the net deploy variables, the selected release and owner approval.
- 2026-11-29 06:27 UTC: Lead 10:22 Tbilisi message moves the Devnet release and genuine rehearsal ahead of M3/M4. Main 6d60fa36 is the candidate source. Devnet needs the CR-012 bootstrap decision, matching canonical signer, confirmed role addresses, owner-approved spending and Linux validator acceptance. Public Fly is deferred.
- 2026-11-29 06:32 UTC: Lead 10:28 Tbilisi update restores hosted co-op. Prefer Core for the required items collection, with about 10 Devnet SOL remaining on the runtime authority after setup. Secure Config approval, matching program signer, role and spend approvals, and real validator acceptance are still pending. Alex owns Fly.
