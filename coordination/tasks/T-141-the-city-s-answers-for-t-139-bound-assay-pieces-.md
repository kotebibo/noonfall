---
id: T-141
title: "The city's answers for T-139: bound, assay pieces, finds by name, 503 on the temple, the real Budget.audit and the Tithe view"
lane: net
status: in-progress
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

