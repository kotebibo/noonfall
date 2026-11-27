# sim lane log

Newest at the bottom. Only the sim lane writes here.

- 2026-11-27 20:22 UTC [andria+claude] T-023: C9 sheets in, baselines.json and stats/races/classes/items.json, Sheet.check, Delver.from_sheet, sheet hashes, resim --sheets, vectors regenerated, SIM_VERSION 2. 390 checks pass. Messaged chain, net, client, lead.
- 2026-11-27 20:26 UTC [andria+claude] T-027: Sim.result() and resim result.json carry clearTick, delvers (C11) and items; deaths record tick and cause; C1 run endings (timeout or wipe outside sealed rifts, clear plus a 900-tick spoils window or enrage in sealed ones). 447 checks pass.
- 2026-11-27 20:33 UTC [andria+claude] T-024: class weapons with canon timing and bow arrows; Guard (raise 2, lower 4, front 180, x3 threat at comparison plus 45-tick linger, no regen while raised); Rear Arc and Steady Aim; Shield Bash, Sidestep and Pinning Shot on R (SKILL_3); Root and Numb on monsters; exhaustion. SIM_VERSION 3, 529 checks. Opened T-046 for heavy attacks, crits, hit-stun, the fixed roll and stamina hundredths.
- 2026-11-27 20:35 UTC [andria+claude] T-025: first kills, XP by presence within 240 px (grade 9 pays 1 ... grade 1 pays 9; warden 3 every kill, 5 on floors 8+; lord 15), levels on the tick with their soul power, events first_kill, xp and level, C11 firstKills and xpGained. SIM_VERSION 4, 551 checks.
- 2026-11-27 20:38 UTC [andria+claude] T-026: first-lesson orbs (owner only, 1,800 ticks), normal drops on the loot stream (0.5/1/2%, x10 in a rift), absorption by touch into the first free slot with the no-duplicate and race checks, sealed-rift orbs held for the killing blow and set down beside the owner when the spoils window opens. SIM_VERSION 5.
- 2026-11-27 20:32 UTC [sim] T-029: Pilot.decide (patience + telegraph dodge) and pilot_run.gd headless harness landed; .nfl + sheets sidecar. Full DoD (caves/Hoarfang) waits on T-028/T-009.
- 2026-11-27 20:45 UTC [sim] T-029: merged T-026 orbs; Pilot.decide now reads orbs_for and uses class actives (Shield Bash in cone, Pinning Shot on chasers, Sidestep as fallback dodge); Pilot.record/row preserved under golden hash and a 300-tick byte-equality regression. 919 checks pass.
