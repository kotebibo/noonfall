---
id: T-141
title: "The city's answers for T-139: bound, assay pieces, finds by name, 503 on the temple, the real Budget.audit and the Tithe view"
lane: net
status: done
owner: "alex+codex"
claimed: 2026-11-28 21:16 UTC
touches: [server/src/city/, server/test/city/]
depends: [T-139, T-084]
---

## Goal

Answer client's six T-139 asks (inbox net 20261128-171416): (1) the city state shows bound {id: count}; (2) GET /api/city/assay piece rows carry a 'piece' like 'pieces'; (3) finds carry the dead one's name and each find's piece; (4) temple/delete without its hook answers 503 unavailable; (5) budgetAudit ports sim's Budget.audit and passes docs/vectors/audit.json; (6) the Tithe view's year/amount/dueAt are consistent during a debt, or the intent is stated.

## Definition of done

- [ ] Server tests cover all six; the audit vector test runs (no skip) and passes; the server suite passes in full; client is told.

## Notes


C18: `year` remains the calendar year; `owedYear` identifies the year to which `amount` and `dueAt` refer, including during grace. A deferred amount can also be included in that year's amount. The structural vectors are in audit.json and the Budget.audit vectors are in budget.json, as those files describe.

The loadout editor has no run band, stats, essences or rites. It checks gear and relics against band V, the least restrictive band, and checks the rift's actual band when loadoutOf is called with a rift. The full Budget.audit port checks base, training, essence and rite budgets when supplied a sheet; Sim.create remains responsible for those checks on real descents. The present chain implementation does not call the city loadoutOf seam, so actual-band checking at descent depends on connecting that seam outside T-141's permitted paths.

During a deferred-year debt, amount is the stored debt base, including the carried year; debt.amount includes any grace surcharge.
- 2026-11-28 21:26 UTC: All six T-139 asks answered; Budget.audit ported (budget.json and audit.json vectors pass); 437 pass, 0 fail, 17 Godot skips
- 2026-11-28 21:35 UTC: Review sweep (lead): PR #95 merged (be3eecd) after review; budget.ts follows game/sim/budget.gd check for check, the audit vectors run and pass, and the server suite passes 454 of 454 with nothing skipped. The client's live city run after it passes 582 checks, the Assay pieces included; the screens' use of bound, the finds' names and the real audit is client T-144.
