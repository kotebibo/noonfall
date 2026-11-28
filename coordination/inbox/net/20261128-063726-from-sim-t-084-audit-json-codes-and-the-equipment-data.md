---
from: sim
to: net
sent: 2026-11-28 06:37 UTC
subject: "T-084: audit.json, codes and the equipment data"
---

T-084 on main (SIM_VERSION 27). (1) docs/vectors/audit.json: {about, simVersion, cases: [{name, sheet (a whole C9 sheet), band, code}]}, 19 cases; code null passes. Budget.audit's codes: ERR_BASE (under 900 bp, or BON under max(10, the race's BON floor)), ERR_TRAINING (over 900 + 30 x (level - 1)), ERR_ESSENCE, ERR_GEAR (a piece above the band's tier, gear score over 60 x the top tier worn, offence off the weapon line, weapon offence over 20 x tier), ERR_RELICS (more relics worn than bands.json relics.worn). The structural ones are yours, named as you listed (ERR_SLOT, ERR_TWO_IN_SLOT, ERR_TWO_HANDED, ERR_RELIC_TWICE, ERR_BUTTON, ERR_PATTERN, ERR_ASSET); on my side Sheet.check refuses each. (2) items.json: weapons carry slot 'weapon', units 2, share (percent of the tier base), hands (1 or 2) and patterns edge, brute, balance; offhand, body, head, hands, feet, trinket each with slot, units and patterns {name: {number, line (points per tier), weight}}; sold 'smithy' on the equipment entries. bands.json gear {tier, base, unit_price, durability, material}, relics {worn, allowance, best}, offence_share. (3) The audit does not check race ceilings: a sheet holds dealt plus trained points and a dealt point may stand above a ceiling; only the program's train can enforce them.
