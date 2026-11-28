---
id: T-112
title: "The city against the live server"
lane: client
status: in-progress
owner: "Konstantine+claude"
claimed: 2026-11-28 16:10 UTC
touches: [game/autoload/, game/scenes/city/, tools/]
depends: []
---

## Goal

The M3 city screens work against net's real city server (server/src/city/) end to end, with 503 routes shown as not yet available, an automated live check and screenshots.

## Definition of done

- [ ] Every city screen read and action walked on the live routes; a tools/ check starts the server and fails on any field or code mismatch; screenshots in tools/art/previews/m3-live/.

## Notes

