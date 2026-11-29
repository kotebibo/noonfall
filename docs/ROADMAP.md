# Noonfall roadmap: from the slice to the full game

On 2026-11-28 the owner decided to build the whole game designed in the vault, not only the 48-hour slice. The slice becomes milestone 1. This file is the order of work from there to a mainnet launch: nine milestones, what is playable at the end of each, the systems each lane builds, the contracts to write or amend, the risks, and the decisions only the owner can take.

**How to use it**

- M2, M3 and M4 are cut into task files: `coordination/tasks/T-047` to `T-108` and `T-112` to `T-137` (T-109 to T-111 are sim tasks made along the way). Claim them as usual (`python tools/coord.py claim T-NNN --who "<person>+<agent>"`).
- M5 to M9 have one backlog line per task below. When half of a milestone's tasks are done, the lead turns the next milestone's lines into task files with `coord.py new`, starting with that milestone's contracts task.
- Every milestone opens with a lead task that writes its contracts into `docs/CONTRACTS.md` ahead of the code (as on 2026-11-27). Lanes start on the parts the contracts fix first.
- **Owner** marks a decision only the owner can take (law, money, tokens, custody). **Lead** marks a design choice the lead settles in the vault and records in the lead log.
- Design references are vault note titles; `docs/design/viewer.html` has them all.

## Rules of the order

1. **One band at a time.** Content arrives floor by floor, band by band, with its Baselines and its Margin Rule run before the next band starts. Content that breaks a bound does not ship.
2. **Shared mechanics before content.** Each milestone builds the primitives (statuses, summons, zones, stamped events) that unlock the most essences, monsters and bosses, then the content on top. See the appendix.
3. **Contracts first.** No lane codes against a seam that `docs/CONTRACTS.md` does not yet describe.
4. **Every milestone ships.** It ends on `main`, deployed, with every lane's tests green, the Margin Rule passing for every band that exists, and one public Bell played end to end.
5. **The simulation is the critical path.** Most content is sim work, and the sim lane is one person. Other lanes lend agents to sim tasks that are mostly data and tests, under the sim lane's review (as Alex did on T-029). Never by editing `game/sim/` from another lane's branch.
6. **Art and audio exist.** The art and audio for the whole game are being generated now (`tools/art/fam_*.py`, `tools/audio/*_full.py` on `client/T-015-art-pipeline`). Tasks here wire them in. None of them draws.

## Milestones at a glance

| M | Name | Playable at its end | New contracts |
|---|---|---|---|
| M1 | The slice, shipped | Roll on chain, choose a class, the Lantern Caves slice, training, a band I pool in the Rimehollow against Hoarfang, verified writes, the epitaph | (C1 to C11) |
| M2 | The Bell | The Hollow opens every 30 minutes on one committed seed. The whole of Floor 1 plays with traps and curses. The Rimehollow opens by quake. There are five classes, shards are banked, the chain runs at Bell scale | C12, C13 |
| M3 | Dunmarrow and the False Sky | The city between Bells (stalls, Assay House, bank, temple, Guild, market). Floor 2 is the first dark floor. Equipment, relics and phials become tradeable item assets. The Tithe and the calendar run. Heirs | C14 to C19 |
| M4 | Band I in full | All four Floor-1 rifts and their wardens, the variant wardens, the war camp's hidden bosses, the Floor-1 lords under writ, and the race mechanics of Barbarians, Beastfolk and Dragonkin | C20 |
| M5 | Band II | Floors 3 and 4, variants and the Named, the Pale Sanctum race, the Gilded Ruin's linked wings, Vhal, hidden pieces, and the race mechanics of Humans, Elves and Dwarves | C21, C22 |
| M6 | Band III and the living city | Floor 5, the Bastion of Echoes, the Mute Sovereign, the Undercroft, ghosts and remains, clans and hunting grounds, renown, the Lampless, world events, mages and priests | C23, C24 |
| M7 | The persistent deep | Floors 6 and 7 as persistent worlds with cohorts, ships and weather, Leagueswallow, the Nightfather, lord essences | C25 |
| M8 | Band V and the Last Door | Floors 8 to 10, the Winter Court, the Burning Court, the Dawnkeeper, player cairns, the Six Keys, level 11 | (amendments) |
| M9 | Mainnet readiness | The same game on mainnet where the law allows: USDC pools, an audited program, anti-bot review, cosmetics, a public verifier. Runs alongside M4 to M8 | C26, C27, C28 |

---

## M1. The slice, finished and shipped

**Playable at its end.** The eight steps of canon section 13 on a public URL against devnet: connect a wallet and roll a delver on chain; choose a class and a name; the Lantern Caves, solo or in a party, to level 2; the run verified and written, the training spent; a lobby and a staked band I pass; the Rimehollow and Hoarfang; the re-run, every character updated and the pool paid; the epitaph and a new roll.

**What is left** (board on 2026-11-28; branches ahead of the trunk counted):

| Lane | Open or under way |
|---|---|
| sim | T-006, T-007 (review), T-008, T-009, T-010, T-028, T-029 (in progress), T-046; T-023 to T-027 in review |
| net | T-011 (blocked: Fly access, see below), T-012, T-013, T-040, T-041 (review), T-039 (blocked on T-035) |
| chain | T-018, T-019 (in progress), T-020 (review), T-021, T-022, T-030 to T-037 |
| client | T-014 (in progress), T-015, T-016, T-017 (in progress in local worktrees), T-042 to T-045 |

**Exit.** `main` deployed on Fly with the git stamp; the program on devnet (with the Core asset if T-036 made it, else the fallback); the Demo Script run twice in a row without a manual fix; CR-001 closed; `main` tagged `m1-slice`.

**Risks.** The chain lane holds eleven open tasks and the character instructions (T-030 to T-035) gate the whole demo: keep the loans to chain going until T-035 is in review. The pool demo needs T-021's bot stock.

**Owner.** The event's prior-work rule, in writing (Risks row 4). The Fly app name and an authorised deployment environment: T-011 is blocked on it (net's message to lead of 2026-11-27). Go or no-go on the Core asset stretch (T-036).

---

## M2. The Bell: the Lantern Caves whole

**Playable at its end.** The Hollow opens on the hour and half hour UTC with one seed per Bell, committed before it on chain and revealed after its last floor closes. Parties form on a board, lock at the five-minute gate and enter the whole of Floor 1: a centre, four zones by start zone, the outer edge, about 41 rooms. The floor has Goblins, Ghouls with their cores, Burrow Gnomes, Slimes, roaming packs, traps and curses. On six Bells in ten the Rimehollow's mouth opens after a quake, and a party can take its warden for three rolls delivered by the relay. Floor 1 closes 12 minutes after the Bell, and Noonfall returns the living with their shards, which are credited to the character after the verdict. Mender and Caster join the three slice classes. The chain writes every descent of a busy Bell in batches. Band I pools run on a schedule. The portal to Floor 2 is placed but stays shut until M3.

**Systems by lane**

- **sim:** descent config on the Bell, the seed tree and five streams, stamped events, Noonfall at the close tick (T-048); the Floor 1 generator (T-049); the rest of Floor 1's roster (T-050); hazards, traps and curses (T-051); open rifts and the Rimehollow inside a descent (T-052); the first skill primitives and the Floor-1 essences (T-053); Mender and Caster (T-054); shards, carry weight and the idle counters (T-055); the Margin Rule for five classes (T-056).
- **net:** the Bell clock and header v2 (T-057); Bell seeds (T-058); stamped events in the relay (T-059); the server database (T-060); the verifier pool (T-061); the Bell party board (T-062); the first shard credits (T-063); anti-bot groundwork (T-064).
- **chain:** Mender and Caster on chain (T-065); Character v2 and record_descent v2 (T-066); Bell commitments on chain (T-067); pool series (T-068); the history index and the epitaph wall (T-069); the chain at Bell scale (T-070); program hygiene (T-071).
- **client:** the Bell on screen (T-072); Floor 1 on screen (T-073); every monster family from the manifest (T-074); Mender and Caster in the client (T-075); open rifts on screen (T-076); the haul screen (T-077); the full audio set (T-078).
- **lead:** the M2 contracts and the vault decisions they need (T-047).

**Contracts**

- New **C12 Bell schedule and seeds**: one committed seed per Bell shared by every party, floor timers counted from the Bell, and which generator streams are shared and which are private.
- New **C13 Stamped events**: server facts reach the log on an exact tick (the per-tick salt and warden rolls first), so each run still re-runs alone.
- Amend **C1**: the config gains `bell_offset`, the layout and party seeds, the entry floor and `tether`; the result gains the haul, contribution and idle.
- Amend **C3**: header v2 with the Bell id and offset, and the stamp records in the body.
- Amend **C4**: a `claim` message and stamped TICK frames; rooms bound to a Bell.
- Amend **C5**: Bell routes, the shard balance, the run log download, epitaphs and history.
- Amend **C6**: `commit_bell`, `reveal_bell`, `migrate_character`, and classes 4 and 5.
- Amend **C7**: `floors.json`, `traps.json`, monster archetypes, traits and affinities, open rifts with weights and anchors, skill ids.
- Amend **C9**: `riftBells` and `curses` in the sheet.
- Amend **C10**: Character v2 (first portals, curse stacks, last Bell, rift Bells, a version byte).
- Amend **C11**: per delver `shards`, `portals`, `curses`, contribution and idle; the run's rift entries.

**Risks**

- Sim cost per tick on a 41-room floor with five delvers and roaming packs is unmeasured (T-050 and T-061 measure it). If one core cannot verify a Bell's logs in time, the verifier pool needs more machines before M3's bigger floors.
- Stamped events are the first time the relay injects facts. A bug there desyncs every run. T-059 must pass paired replay before the sim depends on it.
- Character v2 is the first migration of live accounts. Rehearse it on a copy of devnet state first.
- A Bell every 30 minutes with few players means empty Bells: solo stays first-class (T-062).

**Owner.** Object storage for backups and logs, and its cost (T-060). A paid RPC provider (T-070). The multisig's members for the upgrade authority (T-071). Whether Bell accounts are kept or reaped each season (T-067). Stakes stay devnet SOL.

**Tasks**

| Task | Lane | Short title | Needs |
|---|---|---|---|
| T-047 | lead | M2 contracts and vault decisions | - |
| T-048 | sim | Descents on the Bell | T-047, T-028, T-027 |
| T-049 | sim | Floor 1 whole | T-048 |
| T-050 | sim | Floor 1 monsters | T-049, T-007 |
| T-051 | sim | Hazards, traps and curses | T-049, T-047 |
| T-052 | sim | Open rifts on the Bell | T-048, T-049, T-009 |
| T-053 | sim | Floor-1 essences and the first skill primitives | T-006, T-050 |
| T-054 | sim | Mender and Caster | T-024, T-047 |
| T-055 | sim | The haul: shards, carry weight, idle counters | T-048, T-025 |
| T-056 | sim | Margin Rule, five classes, sizes 1, 3 and 5 | T-010, T-053, T-054 |
| T-057 | net | The Bell clock and header v2 | T-047, T-012 |
| T-058 | net | Bell seeds: commitment, reveal, party seeds | T-057, T-013 |
| T-059 | net | Stamped events in the relay | T-057, T-047 |
| T-060 | net | The server database | T-011 |
| T-061 | net | The verifier at Bell scale | T-060, T-048 |
| T-062 | net | The Bell party board | T-057, T-060, T-014 |
| T-063 | net | First shard credits | T-060, T-055 |
| T-064 | net | Anti-bot groundwork | T-060, T-055 |
| T-065 | chain | Mender and Caster on chain, 30 portraits | T-032, T-054 |
| T-066 | chain | Character v2 and record_descent v2 | T-033, T-047 |
| T-067 | chain | Bell commitments on chain | T-047 |
| T-068 | chain | Pool series | T-018, T-022 |
| T-069 | chain | History index and epitaph wall | T-060, T-035 |
| T-070 | chain | The chain at Bell scale | T-040, T-035 |
| T-071 | chain | Program hygiene and multisig upgrades | T-022 |
| T-072 | client | The Bell on screen | T-057, T-017 |
| T-073 | client | Floor 1 whole on screen | T-049, T-051, T-015 |
| T-074 | client | Every monster family from the manifest | T-015, T-050 |
| T-075 | client | Mender and Caster in the client | T-054, T-043 |
| T-076 | client | Open rifts on screen | T-052, T-016 |
| T-077 | client | After Noonfall: the haul screen | T-055, T-063, T-017 |
| T-078 | client | Audio for the whole Hollow | T-016 |

---

## M3. Dunmarrow and the False Sky

**Playable at its end.**

- **In the city.** Between Bells a character lives in Dunmarrow. It buys torches, flares, rations and draughts at the stalls, sells its tier-1 finds at the Assay House, and banks shards and items in its vault. It names an heir, deletes an essence at the temple, gets its grade card at the Guild and buys the Tether for its party. It lists a relic on the market for shards.
- **In the Hollow.** The Floor 1 portal opens. A party that holds its ring descends to Floor 2, the False Sky: four dark regions of glades where torches, hunger and rations matter. Floor 2 has the Sabre Cats and Werewolves, the Barrowfields' Gravefiends, the Shale Wyrm and Cairn Golems, the Sump, and the orc war camp.
- **Items.** Equipment of tiers 1 to 3 is worn and audited, and wears. Chests, Mimics and wardens give equipment, the first four-digit relics, riftkeys and filled phials. Every find carried out of a verified run is minted to the holder's wallet as a Core asset with a 5% royalty. An asset carried into the Hollow is frozen. It is thawed, burnt or moved to whoever carried it out.
- **The calendar.** Twelve entered Bells make a year. The Tithe falls due by race. A character that cannot pay through grace is condemned on chain.

**Systems by lane**

- **sim:** light, hunger and consumables (T-080); portals and Floor 2 (T-081); Floor 2's roster (T-082); its essences with summons, pins, buffs and reveals (T-083); equipment and the gear audit (T-084); chests, relics and finds (T-085); wear and in-party remains (T-086); phials (T-087).
- **net:** the shard ledger (T-088); stalls, the Assay House and prices (T-089); the bank, heirs and the duty (T-090); the temple, the Guild and the Tether (T-091); the calendar and the Tithe (T-092); the item registry (T-093); the market on the shard rail (T-094).
- **chain:** item assets and the purse (T-095); items carried in and settled (T-096); market settlement (T-097); deletion, Tithe and condemnation writes (T-098); heirs (T-099); item metadata (T-100); items at scale (T-101).
- **client:** Dunmarrow and the bank (T-102); stalls (T-103); inventory and equipment (T-104); the temple and the Guild (T-105); the market and wallet items (T-106); the False Sky in the dark (T-107); the calendar, the Tithe and the epitaph wall (T-108).
- **lead:** the M3 contracts and the vault conflicts they settle (T-079).

**Contracts**

- New **C14 Shard ledger**: one off-chain currency that only verified runs can mint, every entry carrying a source or a sink (guard G4).
- New **C15 City services**: every city action is one server transaction outside the simulation, with its refusals and the home of each price.
- New **C16 Item assets**: finds become Core assets only after a verified run; carried assets are frozen for the descent and settled by the re-run; wear lives off chain.
- New **C17 Market**: player trade for shards in which the program, not trust, moves the asset; the wallet rail stays out.
- New **C18 Calendar and Tithe**: the tax that kills, auditable on chain, with a death written without a run.
- New **C19 Heirs and the vault**: what passes at death, to whom, and at what duty.
- Amend **C5**: city, item and wallet-inventory routes.
- Amend **C6**: `delete_essence`, `record_tithe`, `condemn_character`, `name_heir`, `list_item`, `settle_sale`, `delist`, `mint_owed`; `ItemsNotEnabled` retired.
- Amend **C7**: item patterns, tiers, prices, weights and carry limits; `relics.json`.
- Amend **C9**: `items` entries with `asset`, `slot`, `tier`, `pattern` and `wear`.
- Amend **C10**: deletions, Tithe year, heir and parent, purse, item addresses.
- Amend **C11**: items with holder and wear spent, remains, phials.

**Risks**

- **Items: assets or database.** The vault disagrees on whether items are Core assets or database rows (Market and Fees against Item Assets). C10 chose assets with delegates held by `Config`; T-079 must make that the only story before T-093 to T-097 start.
- **Delegate keys.** The `Config` delegates can burn and move players' assets. A leaked authority key is now a theft risk, so T-071's multisig and a separate treasury matter more.
- **Floor 2 cost.** Floor 2 packs reach 15 for five players: T-082 measures the cost and may force a pack cap.
- **The city's economy is modelled, not measured.** Watch the weekly report of T-088 from the first week and pull the levers in order.

**Owner**

- Who pays item rent: the purse funded by the owner, as the notes chose, or the house (T-095, T-101).
- Custody of the delegate authority over player items (T-097).
- May an heir be another player's wallet? It helps clans but opens a 30% route for real-money traders (T-090, T-099).
- The condemnation policy: permadeath by tax (T-092).
- The wallet rail (USDC between wallets) and marked shards stay off until a lawyer has answered (M9).

**Tasks**

| Task | Lane | Short title | Needs |
|---|---|---|---|
| T-079 | lead | M3 contracts and vault decisions | T-047 |
| T-080 | sim | Light, hunger and consumables | T-048, T-079 |
| T-081 | sim | Portals and the False Sky | T-049, T-080 |
| T-082 | sim | Floor 2 monsters | T-050, T-081 |
| T-083 | sim | The False Sky's essences | T-053, T-082 |
| T-084 | sim | Equipment and the gear audit | T-079, T-056 |
| T-085 | sim | Finds: chests, the Mimic, relics | T-084, T-052 |
| T-086 | sim | Wear and remains in the sim | T-084, T-055 |
| T-087 | sim | Essence phials | T-053, T-085 |
| T-088 | net | The shard ledger (C14) | T-063, T-079 |
| T-089 | net | Dunmarrow I: stalls, Assay House, prices | T-088, T-080 |
| T-090 | net | Dunmarrow II: bank, heir, duty | T-088 |
| T-091 | net | Dunmarrow III: temple, Guild, Tether | T-088, T-062 |
| T-092 | net | The calendar and the Tithe (C18) | T-088, T-079 |
| T-093 | net | The item registry | T-060, T-086 |
| T-094 | net | The market on the shard rail (C17) | T-088, T-093, T-097 |
| T-095 | chain | Item assets (C16) and the purse | T-036, T-037, T-079 |
| T-096 | chain | Items carried in and settled | T-095 |
| T-097 | chain | Market settlement on chain | T-095 |
| T-098 | chain | Temple and Tithe on chain | T-066, T-079 |
| T-099 | chain | Heirs on chain | T-066 |
| T-100 | chain | Item metadata and wallet view | T-095 |
| T-101 | chain | Items at scale on devnet | T-096 |
| T-102 | client | Dunmarrow and the bank | T-090, T-079 |
| T-103 | client | Stalls and the Assay House | T-089 |
| T-104 | client | Inventory and equipment | T-084, T-093 |
| T-105 | client | The temple and the Guild | T-091 |
| T-106 | client | The market and wallet items | T-094, T-100 |
| T-107 | client | The False Sky on screen | T-080, T-081, T-082 |
| T-108 | client | Calendar, Tithe, epitaph wall | T-092, T-069 |

### Lane balance, M2 and M3

| Lane | Person | M2 | M3 | Note |
|---|---|---|---|---|
| sim | Andria | 9 | 8 | The critical path: lend agents for data and test work |
| net | Alex | 8 | 7 | Owns the new database and the city's server code |
| chain | Nutsa | 7 | 7 | Starts M2 once the M1 character instructions are in |
| client | Konstantine | 7 | 7 | Plus one lead task per milestone and the art direction |
| lead | Konstantine | 1 | 1 | Contracts first in each milestone |

---

## M4. Band I in full: every Floor-1 rift, the Floor-1 lords and three bloods

**Playable at its end.**

- **Rifts.** All four Floor-1 rifts open by the Bell or by an offering on the Cartographer's Stele:
  - the Sanguine Bastion, with Ser Halrec or Duke Veyran;
  - the Verdigris Shaft and the Foreman in the dark;
  - the Iron Barrow, with Ferrun and its two rites;
  - the Rimehollow, with Grusk as its variant warden.
- **Hidden bosses.** The orc war camp hides the Orc Warchief behind three drums, and the Overlord on one Bell in eight.
- **Floor lords.** Morrowgrim and Old Hollowmaw wake on their Bells for one Tethered party that holds a Guild writ. Their regalia and lordstones are item assets.
- **Race mechanics.** Barbarians take their marks and may give a Last Gift. Beastfolk bind pact-beasts and use their clan senses. Dragonkin set their heart reserve and learn the Old Tongue.
- **Pools.** There are band I pools for every sealed rift.

**Contracts.**

- New **C20 Bloodlines**: race mechanic state on chain and in the sheet, bounded by the band caps (40 to 200 bp-equivalent).
- Amend **C7**: the rift sheet schema and `lords.json`.
- Amend **C10** and **C11**: rites, lasting marks, lordstones, regalia and lord first kills.
- Amend **C13**: writ and lord-waking stamps.
- Amend **C15**: writs, race halls and the Stele.
- Amend the **deal** (C6 and C10): Beastfolk clan and talent draws, and the Dragonkin heart reserve, with new vectors.

**Risks.** Floor-lord health against the compressed timers is unmeasured (Risks row 8): a five-player Morrowgrim needs about 34 damage per delver per second. Measure with five reference pilots before the numbers are frozen. Race mechanics must hold the Margin Rule at the band cap. Five wardens and both Floor-1 lords have no essence written yet.

**Owner.** Writ prices and riftkey sale prices are shard faucets and sinks (accept them in Sinks and Faucets), and so are the race halls' prices. Permanent rites written on chain outside the stat budget (Iron Barrow) are a policy line. T-112 adds: the Vampire's band (recommended: band II, rated 5), who pays a `Bloodline`'s rent (default: the owner's wallet), whether the Assay House buys regalia and lordstones (default: no), and the Last Gift as a death a player chooses for a gain.

**Backlog**

- lead: M4 contracts (C20 and the amendments); write the missing essences (the Floor-1 lords, and the warden forms for Halrec, the Foreman and Ferrun) into the vault; settle the Vampire's band.
- sim: The rift sheet: one field effect, 0 to 3 device kinds and one special rule per rift, as data every later rift reuses.
- sim: The Cartographer's Stele: an offered grade-8 noonshard biases that party's quake (70/10/10/10), so noonshards keep their family.
- sim: The Sanguine Bastion: the Forsworn Curse and fonts, the Forsworn Mark, Ser Halrec's Oath of Ruin break window; Ossuary Knight, Charnel Golem and Hollow Mail with their essences.
- sim: Duke Veyran: Blood Thralls and the Feast, the Heart, Mist Step; the Vampire essence and its reprieve.
- sim: The Verdigris Shaft: lamps and oil, the hidden wall and the seam chest, Stonecloak, Blackdamp and Firedamp; the Goblin Hornblower and Sapper.
- sim: The Iron Barrow: the lodestone pull, Ferrun's Anvil Verdict and Lodestar, the Quicksilver and Anvil rites; Ridge Stalker and Ramhorn with their essences.
- sim: Grusk: Rimeblood, Smother and Deep Cold; the Rimefox and its essence; the Troll orb.
- sim: The war camp's hidden bosses: three drums in 2,700 ticks, the Orc Warchief (War Cry, the banner, Loom), the Overlord on one Bell in eight; the Orc Warchief essence.
- sim: The floor-lord frame: waking interval, rests, tolls (at most 40% a fight), Reeling, the leash reset after 300 ticks, the enrage pattern book, rewards held until verification.
- sim: Morrowgrim (the Shroud of Doubt, Dread Howl and fear) and Old Hollowmaw (the pull, the pit as a ruin, anchors, Shelf Break).
- sim: Barbarians: six mark stages, Raw Mark, the Ember, Iron and Feral branches; Last Gift handled at the heir's reveal.
- sim: Beastfolk: bloodline clans and their senses, the pact rite, the Summon, Empower and Sense beasts by stage.
- sim: Dragonkin: the heart reserve's three sets locked at the gate, the four Words, Dread Presence.
- sim: The Margin Rule for band I with the rites, every band I warden and the race mechanics at their 40 bp cap.
- net: Writs and the lord calendar: filing before the Bell, poaching rules, the waking stamp, lordstone and regalia credits held until verification.
- net: The race halls on the ledger (the mark-house, the pact-ring, the brood-house), checking level and Bells.
- net: The Stele offering service, and the free ladder and practice seeds for every band I rift.
- chain: Bloodline accounts (C20): marks, branch, Raw Mark ticks, clan, talent, pact, heart set and Words, written by the authority after a purchase and by record_descent for proving counts.
- chain: The deal v2 in reveal_character: the Beastfolk clan and talent draws and the Dragonkin heart reserve, with new deal vectors.
- chain: Last Gift: a death by choice that passes one essence to the wallet's next character at its reveal.
- chain: Rites and lasting marks on the character (the Iron Barrow rites, the Forsworn Mark and its temple lift); record_descent v3.
- chain: Regalia and lordstones as item assets, and lord first-kill records; pools for every band I sealed rift.
- client: The four rifts on screen: rim colours, lamps and oil, the lodestone's hum, the curse meter, Grusk's thaw.
- client: Floor-lord fights: tolls and Reeling, the leash warning, the Shroud's hidden allies, the pit.
- client: Race mechanic screens and effects: the mark-house, pact beasts, heart sets and Words.

**Tasks** (cut from the backlog above on 2026-11-28; the contracts are T-112's, in `docs/CONTRACTS.md`)

| Task | Lane | Short title | Needs |
|---|---|---|---|
| T-112 | lead | M4 contracts (C20 and the M4 blocks), the lord and warden essences, the Vampire's band | T-079 |
| T-113 | sim | The rift sheet and devices.json | T-112, T-052 |
| T-114 | sim | The Cartographer's Stele and offerings | T-112, T-113, T-082 |
| T-115 | sim | Sanguine Bastion and Ser Halrec | T-112, T-113, T-051 |
| T-116 | sim | Duke Veyran and the Vampire essence | T-115, T-085 |
| T-117 | sim | The Verdigris Shaft and the Foreman | T-113, T-080, T-085 |
| T-118 | sim | The Iron Barrow, Ferrun and the two rites | T-113, T-084 |
| T-119 | sim | Grusk, the Rimefox and the Troll orb | T-113, T-052 |
| T-120 | sim | The war camp's Warchief and Overlord | T-112, T-082, T-083 |
| T-121 | sim | The floor-lord frame and lordstones | T-112, T-049, T-059 |
| T-122 | sim | Morrowgrim and Old Hollowmaw | T-121 |
| T-123 | sim | Barbarians | T-112, T-084 |
| T-124 | sim | Beastfolk and deal.gd v2 | T-112, T-083 |
| T-125 | sim | Dragonkin | T-124 |
| T-126 | sim | Margin Rule, band I with M4 | T-056, T-115, T-117, T-118, T-119, T-123, T-124, T-125 |
| T-127 | net | Writs, the lord calendar, lord_wake, the chief's claim | T-112, T-059, T-091 |
| T-128 | net | The race halls, the Last Gift desk, the lift | T-112, T-088, T-091 |
| T-129 | net | Stele offerings in the city, the free ladder, practice seeds | T-112, T-058, T-089 |
| T-130 | chain | Bloodline accounts (C20) | T-112, T-066, T-071 |
| T-131 | chain | The deal v2 and its vectors | T-112 |
| T-132 | chain | Last Gift | T-130, T-098, T-099 |
| T-133 | chain | Rites, lasting marks, lord essences, record_descent v3 | T-112, T-066, T-096 |
| T-134 | chain | Regalia, lordstones, LordFirst, band I pools | T-133, T-095, T-068 |
| T-135 | client | The four rifts on screen | T-114, T-115, T-117, T-118, T-119, T-076 |
| T-136 | client | Floor-lord fights and writs on screen | T-120, T-121, T-122, T-127 |
| T-137 | client | Race mechanic screens and effects | T-130, T-128, T-123, T-124, T-125 |

| Lane | Person | M4 tasks | Note |
|---|---|---|---|
| sim | Andria | 14 | The critical path again: T-113, T-121 and T-123 to T-125 unblock the rest; lend agents for the data-heavy rifts |
| net | Alex | 3 | |
| chain | Nutsa | 5 | T-130 and T-131 first; both start from the contracts alone |
| client | Konstantine | 3 | Plus T-112 |

---

## M5. Band II: the Long Walk and the Stair

**Playable at its end.**

- **Floors.** Floor 3 has three roads, the Convergence, the Hagwood and its Weaver's Hearth. Floor 4 is a climb of 30 stages with its rare hunters and dens.
- **Monsters.** Variants, elder strains and the Named walk every floor. A Named remembers the party through Hardening and Grudge.
- **Rifts and the lord.**
  - The Pale Sanctum is a race between parallel copies: the first verified clear of a Bell takes the rolls, against the Last Vigil.
  - The Gilded Ruin links up to three parties into wings that crack the Likeness's shells for each other. If cross-wing events cannot be proved, it ships as a single-party rift.
  - Vhal the Blighted Pilgrim can close the portals.
- **Hidden pieces.** Seams, crawlways, the six cheap rites, the Scales Room, the Barter Maze and the three fragments that open the Undercroft.
- **Race mechanics.** Humans prove Keen. Elves bind a wisp. Dwarves attune a relic.
- **Band II.** Baselines (240 HP), essences, the Margin Rule and pools.

**Contracts.**

- New **C21 Hidden pieces and the Codex**: one-time pieces, rites (at most 180 bp) and fragments per character; the Codex per account.
- New **C22 Linked runs**: parallel parties that race or share a fight through stamped events, each log still re-running alone.
- Amend **C6** for band II pools.
- Amend **C7**, **C9**, **C10** and **C11** for variants, the Named, hidden-piece flags and fragments.

**Risks.** The Gilded Ruin is "the least proven idea" in the vault: build its single-party form first and add the link only behind a test. The Pale Sanctum's reliquary waits on a re-run that may take longer than its 1,800-tick window. The Named roster (four per floor, about 40 in all) is not written.

**Owner.** None new. Fragments on the market is a Lead choice.

**Backlog**

- lead: M5 contracts (C21, C22); settle whether Keen takes an essence slot (Humans against Non-essence Powers); write band II's Baselines and the Named rosters.
- sim: Variants, elder strains and the Named: borrowed skills from the twelve donor families, Hardening and Grudge, the floor rosters.
- sim: Floor 3, the Long Walk: three roads, the Convergence, the Hagwood's false exits, Weaver's Hearth (stamped occupancy), Blight.
- sim: Floor 3's roster: Sprite, Wraith and Hag-lantern (ethereal), Strigbear, Dryad, Homunculus, Blank Idol, Omen Crow.
- sim: Floor 4, the Stair: 30 stages from room seeds, kill to climb, landings, the rare hunter every 6,000 ticks, the Manticore and Ogre dens.
- sim: Band II essences: Blank Idol, Omen Crow, Barrow Knight, Stormcoil, Manticore and Ogre; auras and the seeded random active.
- sim: The Pale Sanctum: the Hush and votives, the Last Vigil (Pale Ward, Named memory, Vesper Toll), the reliquary opened by stamp.
- sim: The Gilded Ruin: wings, Gilt, the Mirrorwood's reflections, the Likeness's Faces and Crystallise with shell-broken stamps; the single-party fallback first.
- sim: Vhal: the Unmaking's plates, Blight pools, the portals closing.
- sim: Hidden pieces: seams, crawlways, the six cheap rites and the 180 bp cap, the Scales Room, the Barter Maze, the three fragments.
- sim: Humans' Keen ranks with proving hits; Elves' senses, wispcraft and Breath; Dwarves' Maker's Hand on an attuned relic.
- sim: The Margin Rule for band II (Baseline HP 240, heavy 76) with Keen, wisps and attuned relics at the band cap.
- net: The Pale Sanctum's race coordinator: the board relay, claims in kill-tick order, the verification queue, the reliquary stamp.
- net: Linked wings: gathering up to three parties, stamps delayed 30 ticks between their logs, the rule for a wing whose partner drops.
- net: The Codex store (Rumour, Seen and Proven per account) and the Guild's dossier sales.
- net: The chapter-house, the grove and the Makers' Hall on the ledger; smith registration and the forge-work quota.
- chain: Hidden-piece and rite flags (C21), fragments as bound items; record_descent v4.
- chain: Bloodline v2: Keen ranks and proving hits, the wisp's element and rank, the attuned relic and its waking Bell.
- chain: Band II pools, with the Pale Sanctum's sealed form and practice seeds.
- client: Floors 3 and 4 on screen: the Hagwood, the stage climb, the Named nameplates with their hardening icons.
- client: The Pale Sanctum's race board and the Gilded Ruin's wing banner.
- client: The Keen stance, the Breath bar and the wisp, hearing pips, the Codex viewer.

---

## M6. Band III and the living city

**Playable at its end.**

- **Floor 5.** The Cinder Reach has four open fields with heat, lava and the Slagmere's tide.
- **Rifts and lords.**
  - The Bastion of Echoes is a seeded maze around Hael. It has a Hollow Echo that takes a level, and a golden chest that may hold a Waking Ember.
  - The Mute Sovereign seals essence skills.
  - The Undercroft (B1) has its fragment door, the Splicing Bench and the Curator.
- **Ghosts and remains.** Other parties' ghosts are drawn 300 ticks behind. Their remains can be looted, returned or walked again by the heir.
- **Clans and renown.** Clans hold the Floor 5 hunting grounds. Renown opens Guild requests, reviews and exams.
- **The Lampless.** Cutpurses rob near portals, and the Ashlot has its fence and its loan.
- **World events.** The Eclipse and rift quakes are announced.
- **Mages and priests.** They learn at the Spire and the temple.
- **Band III.** Pools.

**Contracts.**

- New **C23 Clans and renown**: social state off chain; hunting-ground effects enter runs as stamps.
- New **C24 Ghosts and remains**: other parties' ghosts are pictures only; remains are published and taken by stamp, and the first verified take wins.
- Amend **C10** and **C11**: level loss, locked slots and the eleventh slot.
- Amend **C13**: remains published, item granted and ground flags.
- Amend **C15**: requests, exams, the Ashlot and the Spire.

**Risks.** Floor 5's open fields of 96 x 60 tiles need spatial partitioning in the sim. The trailing verifier has to keep up with live play at 300 ticks behind. Level loss interacts with pool bands.

**Owner.** Whether a clan banner may give anything at all. It must never be power.

**Backlog**

- lead: M6 contracts (C23, C24); settle the remains rule (Item Assets against Ghosts and Remains); band III Baselines (270 HP); the 64-word last-words lexicon.
- sim: Floor 5, the Cinder Reach: four open fields with spatial partitioning, Heat and lava, ash squalls, the tide and the causeway.
- sim: Floor 5's roster and essences: Cinder Dead, Pyre Wisp, Ifrit, Drake, Redbellow, Gorgon, Troll, Tainted Shade, the Goblin Sapper; Death Flare, petrification, the two-slot essence.
- sim: The Bastion of Echoes: the maze generator (shortest route of 5), Resonance, Hael's Mazewalls and sentinels, the Hollow Echo (level loss), the golden chest (the Waking Ember).
- sim: The Mute Sovereign: the Hush ring sealing essence actives, Edict, Decree and its interrupt toll.
- sim: The Undercroft: the fragment door, variant and native rooms, the 12-party cap by stamp, the Splicing Bench, the Curator's plinths and bookcases.
- sim: World events: the Eclipse on Floors 3 to 5, rift quakes and lord stirrings, all announced.
- sim: Non-essence powers: mages (spells, mana, cast time), priests of the Triune Lamp (rites, grace in light), Anointing, under the parity rules.
- sim: The Lampless gangs: the Snatch, the Douser, the debtor flag by stamp.
- sim: Other parties' remains by stamp, and the 6-byte ghost-track writer in the re-run.
- sim: The Margin Rule for band III (270, heavy 85) with mages and priests.
- net: The trailing verifier and ghost tracks (C24): re-run as logs arrive, 300 ticks behind, served per floor and Bell.
- net: Remains: publication, first verified take wins, the salvage duty and returns, the heir's grave-walk instances.
- net: Clans (C23): charter, roster, vault, merit, upkeep, the weekly reckoning, the hunting grounds' stamps.
- net: The renown ledger, Guild requests, reviews and exams on published seeds.
- net: The Ashlot: the fence, the black market, the loan; the Spire's tuition.
- chain: Level loss and the locked slot; the eleventh slot and the Waking Ember as an item asset.
- chain: A Clan account for names and banners, or a decision to keep clans off chain.
- chain: Band III pools; strike_clear for a clear found bad after posting.
- client: Floor 5 on screen (fields, heat haze, the tide), the maze, the Undercroft and the Bench.
- client: Ghosts and remains: faint figures, inspection, last words, the grave-walk.
- client: Clans, renown shown only through the city's answers, the request board, a walkable plaza with other players.
- client: The spell bar, the cast bar and the grace indicator.

---

## M7. The persistent deep: band IV

**Playable at its end.**

- **Persistent floors.** Floors 6 and 7 are persistent worlds. Overlapping cohorts share them through facts the server stamps into every log. Nobody ever shares a live simulation.
- **Floor 6.** The Saltdeep is a sea of islands, crossed by skiff, with wind, storms and siren song.
- **Floor 7.** The Blackshelf is dark, with Gloom zones and the Dawn Gate's pylons.
- **Lords.** Leagueswallow is fought from the party's deck. The Nightfather is fought among braziers. Their essences, Brine and Discord, are one per character.
- **Remains.** Remains lie for 336 Bells.
- **Band IV.** A band IV benchmark warden (still to be designed) and band IV pools.

**Contracts.** New **C25 Persistent floors and cohorts**: a deep floor is a world seed plus the Bell plus stamped shared facts, never a shared live simulation. Amend **C12** (cohort timers), **C13** and **C24** (persistent remains).

**Risks.**

- Integer ship and water physics are unwritten, as are most Floor 6 and 7 rifts and the second Floor 7 lord.
- Sector sizes (24,576 px of sea) need lazy loading.
- The cohort lock must survive a server restart.

**Owner.** None new beyond M9's.

**Backlog**

- lead: Design the band IV rifts and benchmark warden, the second Floor 7 lord and the Floor 6 and 7 rifts; M7 contracts.
- sim: The persistent floor model: world seed plus Bell plus stamped facts, day and night, weather by Bell, sectors loaded lazily.
- sim: Floor 6, the Saltdeep: the sea chart and islands, skiffs in integer physics, wind, deep water, siren song, Hoard Isle's Mimic, the Jawbone cave.
- sim: Floor 6's roster and essences: Siren Queen, Rotgull Serpent, Tide Broker, Squallmaw, Trench Colossus, Oathbinder, Marionettist; the Brinefather challenge.
- sim: Floor 7, the Blackshelf: four regions, Gloom zones, cliffs, steam vents, the Dawn Gate's pylons.
- sim: Floor 7's roster and essences: Slatehide, Ogre, Grave Regent, Hoardscale, Brass Titan, Cogling, Ruin Sentry, Boiler Crawler.
- sim: Leagueswallow on the ship's deck (four-integer ship state, stations) and the Brine essence.
- sim: The Nightfather (braziers, False Noon, Total Night) and the Discord essence.
- sim: The band IV benchmark warden and the Margin Rule for band IV (300, heavy 95).
- net: The cohort scheduler and the shared-fact store (packs out, lords alive or dead, the door locks), safe across restarts.
- net: Persistent remains for 336 Bells; the navigator's charts from the Codex.
- net: Relay and verifier fleets: several relays behind one router, rooms pinned to a relay, verifier workers on demand.
- chain: Band IV pools; lord essences recorded as one per character; resize accounts if the bestiary outgrows 511 monster numbers.
- client: The sea on screen (ship controls, weather, the chart) and Floor 7's Gloom and pylons.

---

## M8. Band V and the Last Door

**Playable at its end.**

- **Floor 8.** First Light has its Sunwell, and the Winter Court and the Thrice-Risen behind it.
- **Floor 9.** The Star Cairns have golden-era caches and player cairns for every character that died at level 8 or above. The Burning Court and Ocul are here.
- **Floor 10.** The Six Keys open the Last Door for one party in the world at a time. Its first clear is recorded on chain with five names.
- **Lords and wardens.** The Dawnkeeper. Named wardens from Floor 8 down.
- **The Noon Door.** The earned early way home.
- **Level 11.** Reached through the Waking Ember.
- **Band V.** Pools.

**Contracts.** Amend **C12** (cohorts for Floors 8 to 10), **C13** (the Floor 10 lock), **C6** (the first-clear record) and **C10** (the Six Keys as party-held and untradeable).

**Risks.** Floors 8 to 10 are "open design space": their rosters, pack budgets, Floor 10's encounter and how each race's key is earned are not written. Ocul's 31,500 HP does not fit a sealed enrage of 10,800 ticks.

**Owner.** None new.

**Backlog**

- lead: Design Floor 10's encounter, the Floor 8 to 10 rosters and pack budgets, and how each race's key is earned; M8 contracts.
- sim: Floor 8, First Light: the ring of rooms, the Sunwell, fixed shadows, the Wailwing; Named wardens.
- sim: The Winter Court: the Court Lantern, the Thrice-Risen's four lives and altars, Last Winter.
- sim: Floor 9, the Star Cairns: caches, player cairns from the death records, eclipse scars; Aegis Wisp and Jinx Sovereign with their essences.
- sim: The Burning Court: the cinder tide and Scorch, the seven eyes, Ocul (Stilling by aim, Stone Gaze, Mirror).
- sim: The Dawnkeeper (the 7,200-step dial, Hope, the Kept Hour) and the Noon Door spell.
- sim: Floor 10's Threshold and the Door with the Six Keys.
- sim: The Margin Rule for band V (360, heavy 115).
- net: The Floor 10 lock across restarts; player cairns fed from the epitaph index; band V cohorts.
- chain: The first clear of the Last Door recorded with five names; band V pools.
- client: Floors 8 to 10 on screen, Ocul's arena taller than the screen, the Six Keys.

---

## M9. Mainnet readiness

This milestone runs alongside M4 to M8. Nothing in it reaches real money before the owner holds written legal answers.

**Playable at its end.** The same game on mainnet in the markets a lawyer has cleared, with:

- USDC pools;
- a treasury separate from the hot authority;
- an audited program with an agreed upgrade policy;
- anti-bot flags and a 72-hour review window before settlement;
- cosmetics sold directly, with no boxes;
- a public verifier that anyone can run against any result.

**Contracts.**

- New **C26 Review and anti-bot**: flags F1 to F6, the review queue, the entry gate, `strike_clear`, the review window.
- New **C27 Mainnet pools**: USDC mint and vault, the separate treasury, the upgrade authority policy.
- New **C28 Cosmetics**: what is sold, and the guards (G1 to G3) that keep it out of the simulation.

**Risks.**

- Every test in Legal Landscape treats the dealt roll and the drops as chance. The cut issued-kit class was the chance-free fallback, and it is gone.
- Georgia's rules (minimum age 25, an advertising ban, and the June 2026 law on internationally organised electronic games) mean no Georgian pools or advertising until advised.
- Mainnet RPC, archive and storage costs are unpriced.

**Owner.** Every line in "Owner decisions" below.

**Backlog**

- lead and owner: Legal review in each launch market (Legal Landscape questions 1 to 13); the trademark search for "Noonfall" and the boss names.
- net: Flags F1 to F6 from the re-run's telegraph timing, the review queue, the entry gate (wallet 7 days old, 10 free-ladder clears in the band).
- net: The public verifier package and its documentation; log retention priced and kept for ever.
- net: Load and failure tests at 2,000 concurrent players; an incident runbook; a status page.
- chain: USDC pools: the mint field, a pool-owned vault token account, refunds and payouts in USDC.
- chain: A treasury key separate from the hot authority; key rotation; the seed secret rotated each season with the next commitment first.
- chain: strike_clear, the permissionless refund after 604,800 s, reap for settled entries; the 72-hour review window as a program constant.
- chain: An external audit of the program and the server's signing paths; the upgrade authority policy (a multisig or frozen) agreed with the owner.
- chain: Compressed epitaphs, so 100,000 deaths do not lock 400 SOL of rent.
- chain and net: The wallet rail (USDC between wallets, 5% to the treasury) and marked shards, only if the owner decides for them.
- client: The cosmetics shop (sold directly; skins never touch telegraphs, light or silhouette) and the season track.
- client: Phantom and mobile wallet tests, a pinned web3 bundle, an accessibility pass.
- sim: test_sim_isolation and the cosmetics boundary (G2, G3) re-checked; the web and headless hashes compared on every release.

---

## Contracts C12 and up

| # | Contract | Owner | Consumers | Milestone | What it fixes |
|---|---|---|---|---|---|
| C12 | Bell schedule and seeds | net | sim, chain, client | M2 | One committed seed per Bell shared by every party, timers from the Bell, which streams are shared |
| C13 | Stamped events | net | sim, verifier | M2 | Server facts enter the log on an exact tick, so every run re-runs alone |
| C14 | Shard ledger | net | chain, client | M3 | One off-chain currency, minted only by verified runs, every entry sourced |
| C15 | City services | net | client | M3 | Every city action is one server transaction outside the simulation |
| C16 | Item assets | chain | sim, net, client | M3 | Finds mint after a verified run; carried assets are frozen and settled by the re-run |
| C17 | Market | net (chain settles) | client | M3 | Player trade for shards in which the program moves the asset |
| C18 | Calendar and Tithe | net | chain, client | M3 | The tax that kills, auditable, with a death written without a run |
| C19 | Heirs and the vault | net | chain, client | M3 | What passes at death, to whom, at what duty |
| C20 | Bloodlines | chain | sim, net, client | M4 | Race mechanic state on chain and in the sheet, bounded by band caps |
| C21 | Hidden pieces and the Codex | sim | net, chain, client | M5 | One-time pieces and rites per character, knowledge per account |
| C22 | Linked runs | net | sim, client | M5 | Parallel parties race or share a fight while each log re-runs alone |
| C23 | Clans and renown | net | sim, chain, client | M6 | Social state off chain; ground effects reach runs only as stamps |
| C24 | Ghosts and remains | net | sim, chain, client | M6 | Ghosts are pictures only; remains published by stamp, first verified take wins |
| C25 | Persistent floors and cohorts | net | sim, client | M7 | Deep floors as world seed, Bell and stamped facts, never a shared live simulation |
| C26 | Review and anti-bot | net | chain, client | M9 | Flags, review, entry gate and strike_clear before money settles |
| C27 | Mainnet pools | chain | net, client | M9 | USDC vaults, a separate treasury, the upgrade authority policy |
| C28 | Cosmetics | client | net, chain | M9 | What is sold, and the guards that keep it out of the simulation |

## The shard question

Noonshards are the drop, the currency and the Tithe. The canon keeps them "an off-chain balance for now". Never Sold forbids issuing any token, and guard G9 fails the build if the program creates a fungible mint. The marked-shard rule (money-touched shards cannot pay the Tithe) only works while the server holds the ledger. Three ways forward:

| Option | What it is | For | Against |
|---|---|---|---|
| (a) Off-chain ledger, optional public root | C14 as planned. If wanted later, a weekly Merkle root of balances and flows is committed on chain | Matches every note; burning, marking, duties and the Tithe stay simple; nothing to regulate as an asset | Players trust the server's ledger, though they can audit the root |
| (b) Soulbound balances on chain | The shard balance as a field of the `Character` account, minted and burnt only by the authority in `record_descent` and city writes | Visible and checkable per character, still not transferable | Every city action becomes a transaction; marking is hard; rent and fee costs |
| (c) A transferable SPL token | Shards as a token on markets | None the design accepts | Breaks Never Sold, the marked-shard rule and the legal posture (Legal Landscape question 12) |

**Recommendation:** (a) for M3 to M8. Revisit (b) only after the legal review in M9. Never (c) without a lawyer's written answer. **Owner** decides.

"Shard" never means server sharding here. The world is one city and many small simulations of one to five delvers, so it scales by adding relays and verifier workers (M7, M9), not by splitting players into worlds.

## Owner decisions

Each is legal, money, tokens or custody. Each blocks only the milestone named.

| # | Decision | Blocks | Where it comes from |
|---|---|---|---|
| 1 | The hackathon's prior-work rule, confirmed in writing | M1 | Risks row 4 |
| 2 | The Fly app name and an authorised deployment environment | M1 (T-011) | net's message to lead |
| 3 | Object storage, a paid RPC provider, hosting budget | M2 | T-060, T-070 |
| 4 | Members of the upgrade multisig | M2 | T-071 |
| 5 | Who pays item rent: the owner's purse (chosen in the notes) or the house | M3 | Item Assets, Risks row 18 |
| 6 | Custody of the delegate authority over player items | M3 | Market and Fees, T-097 |
| 7 | Whether an heir may be another player's wallet | M3 | Death and Inheritance |
| 8 | Condemnation by an unpaid Tithe (permadeath by tax) | M3 | The Tithe |
| 9 | Writ, riftkey and race-hall prices as faucets and sinks; permanent rites on chain; who pays a Bloodline's rent; regalia and lordstones at the Assay House; the Last Gift as a chosen death | M4 | Floor Lords, Rift - The Iron Barrow, C20 |
| 20 | The Vampire's band: rated 5 (band II, T-047's reading) or by the warden rule (band IV); recorded `rated` grades are permanent on chain | M4 (before the first Sanguine Bastion opens on mainnet) | Vampire Essence, T-112 |
| 10 | The shard question: (a), (b) or (c) above | M9 (default (a)) | On-chain and Off-chain, Never Sold |
| 11 | Real-money pools in any market, only after a lawyer there answers in writing | M9 | Legal Landscape, Rift Passes |
| 12 | The wallet rail (USDC between wallets), the treasury, marked shards | M9 | Market and Fees |
| 13 | Identity, age and sanctions checks: at entry or at payout | M9 | Anti-bot, Legal Landscape q6 |
| 14 | The upgrade authority on mainnet: a multisig or frozen; the audit firm and budget | M9 | Legal Landscape q3 |
| 15 | Cosmetic prices, the season track, whether cosmetics mint to wallets | M9 | Cosmetics |
| 16 | The 5% royalty and the marketplace allowlist | M3 to M9 | Trade Fee |
| 17 | Treasury refunds for server faults as a written rule | M9 | Desync and Disconnect Rules |
| 18 | One-digit relics: enforce "Blind Auction only" with the transfer delegate, or leave it a promise | M8 | Reckoned Relics |
| 19 | The trademark search and the art generator's terms | M9 | Risks rows 5 and 12 |

### Decided by the owner, 2026-11-29

| # | Decision |
|---|---|
| 5 | Item rent: **the owner's purse**, as the notes chose. The game asks the player to top up the 0.05 SOL purse when it runs low (it covers about 7 mints at today's rent); an item that cannot be paid waits. |
| 6 | Custody of the delegate authority over player items: **the program only** (the Config PDA). No person or server key can move an item. |
| 7 | Heirs: **the owner's own wallet only** (`HEIRS_ANY_WALLET` stays off). |
| 8 | Condemnation by an unpaid Tithe: **off for now** (`TITHE_CONDEMN` stays off); an unpaid Tithe bars rooms. Revisit once the economy is tuned. |
| 9 | Writ, riftkey and race-hall prices: **the notes' figures** as starting prices (writs 3,000 and 10,000 shards). Permanent Iron Barrow rites: **allowed**. A Bloodline's rent: **the owner's wallet**. Regalia and lordstones at the Assay House: **not yet**. The Last Gift as a chosen death: **allowed**. |
| 12 | The wallet rail: **now, not at M9.** Items may sell for SOL or USDC in the in-game market alongside shards. The legal review that M9 planned for it is still advised before real money moves on mainnet. |
| 16 | Marketplaces: **the in-game market only** for now; an allowlist (Magic Eden, Tensor) is revisited at M9. The 5% royalty stands. |
| 20 | The Vampire's band: **band II, rated 5**; if it fails the band II balance test, its stat line is cut, not its rating. |
| new | Bell accounts: **reaped each season** (closed, rent recovered); runs stay verifiable from the logs and the seeds published at reveal. |
| new | The Orc Overlord keeps its drawn look (the Warchief's body with blackened armour, horned helm and black banner). |

## Lead decisions to settle in the vault

These are design choices, not money. Each is settled in the contracts task of its milestone (T-047, T-079, and the M4+ contracts tasks).

- **M2 (T-047):**
  - Curse persistence, where Hazards, Status Effects and Stats and Sub-stats disagree.
  - Rear Arc over 90 or 180 degrees.
  - One input record (4 bytes, not 5).
  - The Winded label.
  - The rift mouth's lifetime.
  - The Vampire's band.
  - Focus or staff, and its tier-1 base.
  - Character v2 by reserved bytes or by realloc.
- **M3 (T-079):**
  - Items are Core assets (C10) and Market and Fees follows.
  - Whether city-forged tier-2 pieces are bound or minted (guard G9 says only record_descent mints).
  - The Tithe on death.
  - The posted essence prices.
  - Summon slots in the threat table.
  - Hunger in the slice.
- **M4 (T-112):** the missing lord and warden essences (written); the Stele's weights; the quake window; the Verdigris Shaft's roster; the war drums; lord waking by phase and stamp. Keen and the Mender's link to the Triune Lamp move to M5 and M6, where Keen and priests arrive.
- **M5:** whether Keen takes a slot; whether fragments trade; the Named rosters.
- **M6:** the remains rule (Item Assets against Ghosts and Remains); the last-words lexicon.
- **M7 and M8:** the band IV warden; the second Floor 7 lord; Floors 8 to 10.

## New paths and owners

`coordination/lanes.json` gains three net paths with this roadmap:

- `server/src/db/`: the database and its migration runner (T-060).
- `server/src/city/`: the ledger and the city services (M3).
- `server/test/city/`: the tests for both.

Each lane keeps its schema in its own folder, and the runner in `server/src/db/` applies them all:

- `server/src/chain/migrations/` for chain;
- `server/src/city/migrations/` for the city;
- `server/src/db/migrations/` for the core tables.

### Re-split for parallel work, 2026-11-29

The owner asked for the remaining work to be split so that every lane works at once and nobody waits. Ownership is now by path with no shared files (`coordination/lanes.json`): **chain** (Nutsa) is the on-chain program only (`programs/`, `target/idl/`, `docs/vectors/chain/`); **net** (Alex) holds all of `server/`, including `server/src/chain/`, `server/test/chain/` and `server/scripts/`; **sim** (Andria) keeps rules and content; **client** (Konstantine) gains the wallet bridge (`game/autoload/wallet.gd`, `game/scenes/pool/`) and the reference pilots (`game/sim/pilot.gd`, `pilot_run.gd` and their tests).

- Every open chain task that mixed program and server work was split into a "(program)" task in chain and a "(server)" task in net: T-150 to T-173. Pure-server chain tasks moved to net whole (T-068, T-069, T-070, T-100, T-101 became T-174 to T-178), the wallet bridge T-019 moved to client as T-179, and the pilot work (T-142, with the pilot halves of T-010, T-056, T-115, T-117 and T-122) moved to client as T-180 and T-181. T-021, T-066 and T-095 stay with Nutsa as they are.
- A task's `depends:` names only tasks of its own lane. Each cross-lane meeting is a line in the task body naming the contract and the stand-in it builds against, and the task it joins with. The stand-ins and the details that were missing are in `docs/CONTRACTS.md`, "Parallel work amendment of 2026-11-29" (P1 to P12).
- One lead task per open milestone is the only place where lanes meet: T-183 (M2 joins, with M1's leftovers), T-184 (M3 joins), T-185 (M4 joins). T-186 writes M5's contracts and cut the same way, before M4 ends.
- From M5 on, the cut follows the same rule: every chain backlog line below becomes a (program) task in chain and a (server) task in net, and the lane tables of M2 to M4 above read with this split.

## Appendix: shared mechanics that unlock content

Build each primitive once, in the milestone named, and later content reuses it.

| Primitive | First built | Unlocks |
|---|---|---|
| Hard control (root, pin, stun, immunity after) and DoT rules | M2 (T-053) | Goblin, Cairn Golem, Hoarfang, Squallmaw, Ogre, Gorgon, Manticore and most bosses |
| Stealth and threat clear | M2 (T-053) | Goblin Slinger, Burrow Gnome, Wailwing |
| Ground zones and auras | M2 (T-053) | Slime, Tainted Shade, Rotgull, Brass Titan, Barrow Knight, Thrice-Risen |
| Ambusher hidden state and reveal radius | M2 (T-050) | Burrow Gnome, Sabre Cat, Cairn Golem, Mimic, Hollow Mail, Rimefox, Ridge Stalker, Shale Wyrm |
| Undead core and collapse | M2 (T-050) | Ghoul, Gravefiend, Ossuary Knight, Charnel Golem, Barrow Knight, Grave Regent |
| Stamped events | M2 (T-048, T-059) | Warden rolls, relic supply, writs, the Sanctum race, linked wings, remains, clan grounds, persistent floors |
| Summons with threat slots and lifetimes | M3 (T-083) | Gravefiend, Gorgon, Grave Regent, Wailwing, Marionettist, Hael, Orc Warchief, Thrice-Risen |
| Ally buffs and information effects | M3 (T-083) | Orc Shaman, Saurian Scout, Omen Crow, Tide Broker, Trench Colossus |
| Light sets and the dark telegraph rule | M3 (T-080) | Every floor past 1, the Verdigris Shaft, the Foreman, the Nightfather |
| Gear audit and relic hooks | M3 (T-084, T-085) | Every relic, the Dwarves' Maker's Hand, Hollow Mail's rewind, Oathbinder |
| Rift sheet with devices | M4 | Every rift after the Rimehollow |
| Floor-lord frame (tolls, Reeling, leash) | M4 | Every floor lord |
| Interrupt and break windows | M4 | Ser Halrec, the Last Vigil, the Mute Sovereign |
| Variants, the Named and borrowed skills | M5 | Every floor from 1 down, the Curator, the Floor 8 wardens |
| Line of sight and wall segments | M4 to M6 | Hoarfang's pillars (slice), Hael, the Curator |
| Open-field partitioning | M6 | Floor 5, Floors 6 and 7 |

Monster archetypes (Monster Behaviours) arrive as their first user needs them:

- skirmisher, shooter and brute: in the slice and M2;
- ambusher: M2;
- summoner and caster: M3;
- flier and tower: M5;
- swarm: M7.
