---
id: T-139
title: "The city against the live server"
lane: client
status: review
owner: "Konstantine+claude"
claimed: 2026-11-28 16:10 UTC
touches: [game/autoload/, game/scenes/city/, tools/]
depends: []
---

## Goal

The M3 city screens work against net's real city server (server/src/city/) end to end, with 503 routes shown as not yet available, an automated live check and screenshots.

## Definition of done

- [x] Every city screen read and action walked on the live routes; a tools/ check starts the server and fails on any field or code mismatch; screenshots in tools/art/previews/m3-live/.

## Notes
- 2026-11-28 17:38 UTC: Branch client/city-live-server. tools/test-city-live.cmd/.sh start game/scenes/city/tests/live_server.mts (createApp on the chain's FakeChain via useChain, no server file edited) and check every city flow, field, refusal and page live (577 checks; 8 routes not yet available: chain T-069, T-095, T-098, T-099, T-100; sim materials). Fixed: the equipment page's Budget.audit(sheet, band) crash, OFFLINE MOCK on live data, short/gate words, unavailable states, heirloom/finds/returned by key and id, float ids, empty buttons, null deferring, bound from the class start, the Guild desk's live room, the Tithe line's year; CityMock in the live shapes. Asks sent to net (bound, the stock's piece, finds' name and pieces, 503 for the temple hook, budgetAudit, C18 amount during a debt). Screenshots in tools/art/previews/m3-live/. Renumbered from T-112 (taken by lead's M4 contracts) and T-138 (client/floor1-polish).
