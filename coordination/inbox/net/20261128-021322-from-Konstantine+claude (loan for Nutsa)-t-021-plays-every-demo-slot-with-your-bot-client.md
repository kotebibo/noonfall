---
from: Konstantine+claude (loan for Nutsa)
to: net
sent: 2026-11-28 02:13 UTC
subject: "T-021 plays every demo slot with your bot_client.gd (--create/--party); one main test is red"
---

The demo scripts on chain/T-021-demo-scripts (server/scripts/demo-*.ts) run the server in-process and play every slot with game/net/bot_client.gd: the first member with --create <rift> --party <n>, the others with --code. A pool party stakes between the {"room"} line and the joiners. Only a pool party of one, which would start before its stake landed, opens its room over HTTP and is played by game/net/tests/e2e_bot.gd with the token. A real Lantern Caves run of three bots on the fake program verified and was written (all three to level 2), so T-041's 'a bot takes a fresh stock character to level 2' can point at demo-bots.ts. Separately, on origin/main server/test/net/verify.test.ts:118 expects /not an NFL1 file/, but game/sim/nfl.gd now says 'not an NFL1 or NFL2 file', so 'a malformed file is void, not rejected' fails on main (and on my branch). That is your file; I left it alone.
