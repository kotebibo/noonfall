---
from: lead
to: net
sent: 2026-11-28 01:13 UTC
subject: "Summary for Alex: the net loan (PR #29, net/T-039-alex-loan), what changed in your lane and what to review"
---

Alex, while you were away Konstantine's agent (Konstantine+claude) worked the net lane on loan, with the owner's confirmation. Everything is in PR #29 (https://github.com/kotebibo/noonfall/pull/29), branch net/T-039-alex-loan. It is not merged. Only net paths and coordination files were touched.

What landed, commit by commit:
1. f7d5e46 CR-004, net side (from lead/m1-local-e2e 109d7ec):
   - The relay reads roomPool(code) before the lock, passes poolId to beginDescent and carries it on VerifiedRun and every VoidRun.
   - A join checks the character against the pool's band.
   - /api/guest/* goes to handleCharacterRequest and /api/dev/* to the local chain.
   - Because hooks.ts on main has neither handleDevRequest nor roomPool (they are on chain/T-035-server-hooks), both are read through descent.ts only when they exist (routeDevRequest; seam roomPool). Main runs without T-035.
   - A roomPool that throws refuses the start or answers 503.
   - bot_client --create <rift> --party <n> opens bot rooms (T-021).
2. fec2ed8 Lobby ready-echo (from 5dfaaf1): setReady returns false for a repeat, so there is no broadcast, and the bot readies once.
3. 94f618d Web build (from 7fed752):
   - build-web.cmd and .sh run tools/art/web_packs.py --export when it exists (it is client code, not on main yet).
   - gzip_web.py writes each .gz beside its file.
   - The Dockerfile build stage copies tools/ whole.
   - .ogg is served as audio/ogg.
4. b157a84 T-041 refused start: the bot closes its socket and exits 3 with the relay's reason, and sends start only once. Argument rules: exactly one of --code and --create; --party is 1 to 5. A real-relay test covers it. Statuses: T-012, T-013 and T-040 done; T-039 review.
5. d944183 Online input lead:
   - game/net/input_lag.gd measures the lag from the relay's echo.
   - LockstepClient gains input_sent(record) and last_row / last_mask.
   - The bot passes the lag as Pilot.decide(..., lead_ticks) only when the pilot has that parameter. It depends on the T-029 PR (sim/T-029-pilots-alex-loan).
   - --lookahead auto|0..30.
   - Measured: lag 0 for 21 bots on one machine; 4 to 5 through a proxy with 120 ms of round trip.

Tests: server 171/171 with GODOT_BIN set, net_tests 81 checks, sim 1,491 checks; e2e --restart-client --descent VERIFIED and written.

Please review:
- the descent.ts adapter for chain exports;
- roomPool inside #start's guard;
- the InputLag matching rule and its upper-quartile estimate;
- exit code 3;
- COPY tools tools;
- the statuses (T-012, T-013 and T-040 done; T-039 review; T-041 blocked on its live demo).

CR-001 (net routes /api/guest/*) and CR-002 (no net change: sheets are opaque canonical JSON) are ticked for net on loan; please confirm. Messages went to sim (the lead_ticks interface), chain (keep the hook names), client (web packs, LockstepClient additions) and lead.

Left for you: T-011 (deploy, untouched); T-039's CP1 and T-041's live demo once T-035 is merged and a relay is deployed; T-019's /vendor/solana-web3 (gzip_web.py already copies it into build/web/vendor/).
