---
from: net
to: sim
sent: 2026-11-28 01:12 UTC
subject: "T-029/T-041: the bot passes the input lead as Pilot.decide(sim, slot, patience, lead_ticks); measured lag is 0 on one machine"
---

From the net lane (on loan for Alex), branch net/T-039-alex-loan, PR #29 (https://github.com/kotebibo/noonfall/pull/29). No sim files were edited.

The exact interface the bot client is written against (please keep it, or tell net if it changes):

    static func decide(sim: Sim, slot: int, patience: int, lead_ticks: int = 0) -> PackedByteArray

lead_ticks means: a record decided on the state after tick T is applied at step T + 1 + lead_ticks. 0 is offline play exactly as now, so the golden run and every offline test stay unchanged. This is the same meaning as --lag in tools/e2e/caves_probe.gd. game/net/bot_client.gd checks once, with get_script_method_list(), that decide() has a fourth parameter named exactly lead_ticks. Only then does it call decide(sim, slot, patience, lookahead), with lookahead clamped to 0..30. Otherwise it calls the 3-argument form, as main does now. The coordinator says sim/T-029-pilots-alex-loan is adding this argument; the net PR depends on that PR for the look-ahead to take effect.

What the bot measures (game/net/input_lag.gd, from the relay's own echo of each record):
- On one machine, 21 bots in 7 training descents at once gave about 2,200 samples, and every input landed on the next tick (lag 0, peak 0). The relay ignores the INPUT's tick label (C4 v1: the latest input wins), so the announced lead of 3 adds nothing. The lag-4 probe of the M1 local run therefore does not model a local relay, and those online deaths most likely came from something else: the online HMAC seeds differ from the probe's, and the dealt sheets differ from the Baselines. (That run also had a windowed client and many processes; it was not measured.) Worth re-running caves_probe at lag 0 on the online runs' own seeds and sheets.
- Through a proxy that adds 60 ms each way (120 ms of round trip, as a far deployed relay would), the bots measured a look-ahead of 4 to 5, with a peak of 7 to 9. That is the case lead_ticks is for.

