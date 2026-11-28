---
id: CR-005
title: "begin_descent takes the member's Membership; attempts begun are counted per member"
from: chain
contract: C6
status: open
opened: 2026-11-27 23:28 UTC
---

## What should change

CR-007 and the lead's C6 amendment on main `362e8c9` supersede the attempt counter in points 2 and 3 below. The optional membership at begin in point 1 still applies.

Reading chosen for the amended begin_descent rule (main 22bdca7), built on chain/T-030-characters, T-034.

1. Accounts. To compare Character.descents with the descents recorded in Membership at entry, begin_descent needs the Membership: a pool attempt now passes pool, party AND membership (PDA ['member', pool, owner]) as Anchor optional accounts (the program id in a slot means none). Any one or two of the three without the others, a membership of another party or character, or a party without this character: NotPartyCharacter. C6's accounts column should read 'authority, config, character; for a pool attempt also the pool, the party and the member's Membership'.

2. Counting. 'the party's attempts begun' is kept per member slot: PartyEntry.attempts_begun: [u8; 5]. Each member's begin_descent is its own instruction, so one counter for the party would count one attempt of a party of three three times and break the equality for the second and third members. Per member, the rule reads exactly as the canon means it: skip checks 3 and 4 when Character.descents == Membership.descents_at_entry + PartyEntry.attempts_begun[slot].

3. A void attempt (abandon_descent) is counted as begun but adds no descent, so after one the member is checked strictly from then on. That is the safe side (never admits an out-of-band character) but would refuse one that took band II power in an earlier recorded attempt of the same party. Fixing it needs abandon_descent to see the party (only the authority's path could supply it), so it is left as is and stated here.

Appended fields (no earlier offset moves): PartyEntry.characters [Pubkey;5], best_descent_id u64, attempts_begun [u8;5] (503 bytes); Membership.character Pubkey, descents_at_entry u16 (76 bytes); ClearParams.descent_id and ClearPosted.descent_id; PartyEntered.character and PartyJoined.character. enter_party and join_party take the member's Character as their last account.

Consumers: chain server code only (the transaction builders in server/src/chain, T-035 and T-018). No net or client change.

## Why

The amended C6 text (main 22bdca7) names the Membership and the party's attempts begun but not the accounts that carry them into begin_descent, and a single party counter does not work for parties of more than one. This is the reading that changes no other lane. (Renumbered from CR-004, which chain/T-035-server-hooks had already used for the roomPool seam.)

## Acknowledged by (tick your lane when your side is ready)

- [x] sim
- [ ] net
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
