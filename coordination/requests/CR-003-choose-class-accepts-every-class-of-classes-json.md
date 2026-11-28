---
id: CR-003
title: "choose_class accepts every class of classes.json (1 to MAX_CLASS = 5), not 1 to 3"
from: chain
contract: C6
status: accepted
opened: 2026-11-27 23:16 UTC
---

## What should change

Asked by the lead through the coordinator on 2026-11-28 (full game: Mender and Caster are milestone 2, their art is done). C6 says 'class 1 to 3 in this version, Mender (4) and Caster (5) later (ClassNotAvailable)'. The program on chain/T-030-characters now accepts 1 to MAX_CLASS (constants.rs, one line, now 5) and refuses 0 and anything above with ClassNotAvailable; a cargo test fails if MAX_CLASS stops matching the numbers in game/data/classes.json.

Proposed C6 text for the choose_class check: 'class 1 to MAX_CLASS, every number classes.json defines (5: vanguard, striker, ranger, mender, caster) (ClassNotAvailable)'.

Consumers: net and client see no shape change (same instruction, same error). The sim lane should know a character of class 4 or 5 can now exist on chain: Sim.create / Delver.from_sheet must accept their sheets (classes.json has them; slice 0) or the server must refuse them in rooms until milestone 2. Client: the class screen (T-043) may offer all five.

## Why

The owner decided to build the full game (docs/ROADMAP.md): Mender and Caster are milestone 2 and their art is done, so the program must not refuse them. One named constant keeps a later class a one-line change. (Renumbered from CR-002, which main had already used for the hotbar request.)

## Acknowledged by (tick your lane when your side is ready)

Lead decision (main `362e8c9`, 2026-11-28): C6 now accepts all five classes. The programme already follows this rule and its class tests pass against the amended specification.

Lead decision revised (main `95bcf4d`, 2026-11-28 01:00 UTC): a config class gate. `choose_class` accepts 1 to `Config.max_class` (u8, appended); `set_max_class(n)`, authority only, 3 ≤ n ≤ `MAX_CLASS` = 5; `initialize` sets 3, milestone 2 raises it to 5 with no upgrade. Built on chain/m1-program-finish (T-032 notes): `choose_class` now names `config` as its third account in both builds, so the server's class transaction builder must pass it.

- [ ] sim
- [ ] net
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
