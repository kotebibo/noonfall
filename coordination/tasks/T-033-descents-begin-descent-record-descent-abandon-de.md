---
id: T-033
title: "Descents: begin_descent, record_descent, abandon_descent and death for ever"
lane: chain
status: in-progress
owner: "Konstantine+claude (loan for Nutsa)"
claimed: 2026-11-27 23:15 UTC
touches: [programs/]
depends: [T-032]
---

## Goal

Meets C6, C10 and C11 (DescentRecord). begin_descent locks an alive character and, for a pool attempt, checks the party and the band again; record_descent adds XP and checks the level against XP_FOR_LEVEL (LevelMismatch), adds 30 bp of training per level gained, new first-kill bits, essences with rated grades into empty slots below the new level, bells, descents and deepest floor; or sets the character dead for ever with slot, input hash, tick and cause and empties WalletRecord.living. abandon_descent: the authority at once (a void run), anyone after 7,200 s. items must be empty until item assets ship. Plan - Nutsa P4, hours 12 to 14.

## Definition of done

- [ ] Tests: a locked character cannot train, enter or begin again; after a recorded death every later write is refused; a retried record meets NotInDescent; both abandon paths; reaching level 2 leaves 30 bp unspent; the epitaph fields read back exactly

## Notes

