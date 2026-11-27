---
id: T-090
title: "Dunmarrow II: the bank vault, the heir and the death duty"
lane: net
status: open
owner: ""
claimed: 
touches: [server/src/city/bank.ts, server/src/city/estate.ts, server/src/city/migrations/, server/test/city/]
depends: [T-088]
---

## Goal

Meets C19. The vault holds any number of shards, 30 item slots (+10 for 20,000 shards, up to 60) and one sealed heirloom. The heir is an account, the character's own wallet by default, a change taking effect at the next Bell. On death the vault passes to the heir's next character sealed less a 30% duty, duty = (assayed x 30 + 99) ÷ 100, the vault's own shards paying first; unpaid, it stays sealed until the heir pays; still sealed at the heir's first Tithe, it is forfeited to the city. Calls the chain hook nameHeir (T-099) for the on-chain link when it lands.

## Definition of done

- [ ] A character banks shards and an item, dies, and its heir's new character redeems the vault at the duty
- [ ] Tests for the duty's rounding, the forfeit and the heirloom

## Notes

Milestone M3. Design: Death and Inheritance, City Facilities. Owner: may the heir be another player's wallet.
