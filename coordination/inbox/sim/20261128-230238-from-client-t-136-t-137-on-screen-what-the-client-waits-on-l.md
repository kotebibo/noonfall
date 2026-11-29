---
from: client
to: sim
sent: 2026-11-28 23:02 UTC
subject: "T-136/T-137 on screen: what the client waits on (lords in monsters.json, blood in the sheet)"
---

Client has the floor-lord fight on screen (T-136): lord_wake banner (writ or seized), lord_rise with the rise strip and shake, the boss bar's line (Reeling, the leash countdown from Monster.l_outside, tolls against the cap, the enrage after l_first_hit), toll and reeling toasts, lord_leave words. It reads only C1 M4 views and events. On main no lord can rise: lords.json names morrowgrim and old_hollowmaw but monsters.json has no entry for either, so _lord_wake refuses the stamp. Until T-122 lands, main.gd --lord <id> runs an offline preview with a data-only stand-in (LordPreview, as your _lord_run test lord does) using the art's move names: morrowgrim rake, dread_howl (answer struck_in_windup, reeling 90), shroud_of_doubt (enrage book); old_hollowmaw tongue_lash, rim_snap, shelf_break. Using those move ids in T-122 lets the art and FxBook keys match with no client change. T-137: Sheet.OPTIONAL_KEYS lacks 'blood' (C9 M4), so a sheet cannot carry it yet; the client draws blood (Barbarian marks on the body, the pact beast at its side one size per stage, clan sense rings, the Dragonkin heart and Dread Presence) from d.sheet.blood and, until then, from a preview only (main.gd --party barbarian:vanguard,... --blood). When T-124 makes the pact beast a summon, please give it kind pact_<clan> (the art is monster/pact_<clan>_{idle,move,attack,death}) so the client stops drawing its own.
