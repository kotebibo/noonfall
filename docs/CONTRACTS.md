# Contracts between the lanes

These are the only places where the four lanes touch. Code on both sides of a contract is written against this file, so a lane can change anything inside its own folders without breaking anyone else.

**A contract is frozen.** To change one, open a change request (`python tools/coord.py request ...`) and wait until every consuming lane has acknowledged it. Then change this file and the code in the same pull request.

**The amendments of 2026-11-27** follow that day's change order: SPEC is cut, levelling and the build are the core mechanic, and every character is an on-chain asset from its roll. They were written by the lead ahead of the code. Each amended or new contract ends with **Code that must change**, by lane, so tasks can be made from it. Until a list is done, the code and this file disagree, and this file is the target. Where the design left a choice, the choice is stated in one line marked *Choice:*.

**The amendments of 2026-11-28 (milestone 2, task T-047)** add the Bell: one committed seed per Bell shared by every party (C12), server facts stamped onto exact ticks of the log (C13), and what those two change in C1, C3 to C7 and C9 to C11. Each is a dated block at the end of its contract, ending with **Code that must change** by lane and task (T-048 to T-078). Until a task lands, the text above its block is what the code does and the block is the target. Every *Choice:* line in them is also written in the vault note it settles.

**The amendments of 2026-11-28 (milestone 3, task T-079)** add the city between Bells and items that outlive a run: one off-chain shard ledger (C14), the city's services (C15), item assets on chain (C16, built on CR-009, accepted), the market on the shard rail (C17), the calendar and the Tithe (C18), and heirs and the vault (C19), with what they change in C1, C4 to C7 and C9 to C13. As in M2, each is a dated block or a new contract ending with **Code that must change** by lane and task (T-080 to T-108), and each *Choice:* line is a decision for the vault note it names. Decisions only the owner can take (money, law, custody) are never written here as facts: the contract names the default or the server switch that waits for them.

**The amendments of 2026-11-28 (milestone 4, task T-112)** finish band I: every Floor-1 rift on one rift sheet, the floor lords under writ, the war camp's hidden bosses, and the race mechanics of Barbarians, Beastfolk and Dragonkin. New C20 keeps race-mechanic state in a `Bloodline` account and in the sheet, bounded by the band caps, with the Last Gift. Dated M4 blocks on C1, C4 to C7 and C9 to C16 add the deal v2, the rift sheet and `lords.json`, rites and lasting marks, regalia and lordstones, the `lord_wake` stamp, the Stele, writs and the race halls, each ending with **Code that must change** by lane and task (T-113 to T-137). As in M3, money and policy stay the owner's: writ, race-hall and assay prices are defaults in `prices.ts`, and every *Choice:* line is a lead decision written in the vault note it names.

**The parallel work amendment of 2026-11-29** (below the table, before C1) follows the owner's order to split the remaining work so that every lane works at once and nobody waits. The lanes were re-split by path: chain is the on-chain program only, net holds all of `server/`, the client holds the wallet bridge and the reference pilots. It names the stand-in at every boundary, fixes the program vectors in `docs/vectors/chain/`, freezes the error numbers, and pins the details a lane needed to build alone (version bytes, deal v2 vectors, field numbers, the wallet rail and Bell reaping, the absorb hold, the pilot surface, M4 ids). Where the table below says chain owns a contract, that is the program's half; the server's half of every contract is net's.

| # | Contract | Owner | Consumers | Status |
|---|---|---|---|---|
| C1 | Simulation API | sim | net, client, verifier | frozen (amended 2026-11-27, 2026-11-28 for M2, M3 and M4) |
| C2 | Input record | sim | net, client | frozen |
| C3 | Merged input log (`.nfl`) and input hash | sim | net, chain | frozen (amended 2026-11-27, 2026-11-28 for M2) |
| C4 | Relay protocol (WebSocket) | net | client | frozen (amended 2026-11-27, 2026-11-28 for M2, M3 and M4) |
| C5 | Server HTTP API and the headless verifier | net | client, chain | draft: fields may be added, not removed (amended 2026-11-27, 2026-11-28 for M2, M3 and M4) |
| C6 | Program instructions | chain | net (server), client | draft until the first devnet deploy (amended 2026-11-27, 2026-11-28 for M2, M3 and M4) |
| C7 | Content data (`game/data/*.json`) | sim | client, chain, net | draft: fields may be added, not removed (amended 2026-11-27, 2026-11-28 for M2, M3 and M4) |
| C8 | Asset naming | client | sim (ids only), chain (portraits) | frozen (amended 2026-11-27) |
| C9 | Character sheet | sim | net, chain, client | draft: fields may be added, not removed (new 2026-11-27, amended 2026-11-28 for M2, M3 and M4) |
| C10 | Character account and asset | chain | sim, net, client | draft until the first devnet deploy (new 2026-11-27, amended 2026-11-28 for M2, M3 and M4) |
| C11 | Descent result | sim | net, chain | draft: fields may be added, not removed (new 2026-11-27, amended 2026-11-28 for M2, M3 and M4) |
| C12 | Bell schedule and seeds | net | sim, chain, client | frozen (new 2026-11-28, amended 2026-11-28 for M3 and M4) |
| C13 | Stamped events | net | sim, client, verifier | frozen (new 2026-11-28, amended 2026-11-28 for M3 and M4) |
| C14 | Shard ledger | net | chain, client | frozen (new 2026-11-28, M3; amended for M4) |
| C15 | City services | net | client, chain | draft: routes and fields may be added, not removed (new 2026-11-28, M3; amended for M4) |
| C16 | Item assets | chain | sim, net, client | draft until the M3 items deploy on devnet (new 2026-11-28, M3; its M1 part is CR-009; amended for M4) |
| C17 | Market | net (chain settles) | client | draft: fields may be added, not removed (new 2026-11-28, M3) |
| C18 | Calendar and Tithe | net | chain, client | frozen (new 2026-11-28, M3) |
| C19 | Heirs and the vault | net | chain, client | draft: fields may be added, not removed (new 2026-11-28, M3) |
| C20 | Bloodlines | chain | sim, net, client | draft until the M4 deploy on devnet (new 2026-11-28, M4) |

Units used everywhere: **ticks** (30 per second), **pixels** (16 px tiles), **16.16 fixed point** inside the simulation (`Fx.ONE` = 65536 = 1.0), **angle units** 0 to 255 (0 = east, 64 = south, 128 = west, 192 = north; the screen's y axis points down), integers only.

## Parallel work amendment of 2026-11-29 (lead): every lane builds alone against these contracts

The owner asked for the remaining work to be split so that every lane can work at once and nobody waits. The lanes were re-split by path (`coordination/lanes.json`): **chain** is the on-chain program only, **net** holds all of `server/`, **client** holds the wallet bridge and the reference pilots, **sim** keeps rules and content. A task now depends only on tasks of its own lane. Where it meets another lane it builds against a contract with a named stand-in, and the lead's "M<n> joins" task (M2 T-183, M3 T-184, M4 T-185) wires the real halves together. This block fixes what the stand-ins need, so that each side can start today. Where it changes an earlier block, it wins. Anything it leaves open is a question for the lead (`coord.py msg --to lead`), never a reason to wait.

**P1. Who builds what.** From 2026-11-29 the server's half of every contract is the net lane's, including what the earlier blocks list under "chain" for `server/src/chain/` (hooks, builders, the chain queue, the routes marked *chain* in C5, `sheetOf`, the views, the indexer and `server/scripts/`). The program's half (`programs/`, `target/idl/`) stays chain's, and C6, C10, C16 and C20 stay chain's contracts for what the program does. The C5 seam between `server/src/net/`, `server/src/city/` and `server/src/chain/` (`hooks.ts`) is now inside one lane: it changes without a request. The Wallet autoload (C10) and `game/scenes/pool/` are the client's. The reference pilots (`game/sim/pilot.gd`, `pilot_run.gd`) are the client's, inside `game/sim/` (P9). T-021, T-066 and T-095 (Nutsa, under way) finish as they are, server files included; later work follows this split.

**P2. Program vectors and the fake (C6).** The chain lane writes vectors from its LiteSVM tests into `docs/vectors/chain/<family>.json`, in the same pull request as the instructions they cover. The net lane's `server/test/chain/vectors.test.ts` (first built in T-151) runs every committed file through `fake.ts` and must pass it. Until a file lands, net builds the fake from the contract text, and chain builds from the contract alone.

```json
{ "about": "what the family covers", "program": "<declare_id! of programs/noonfall>",
  "build": {"classGate": true, "treasury": true, "coreAsset": true, "m2": true, "m3": true, "m4": false},
  "cases": [
    { "name": "list_item refuses a frozen asset",
      "clock": {"slot": 1000, "unixTimestamp": 1764400000},
      "keys": ["owner", "authority", "buyer"],
      "before": {"<base58 address>": {"owner": "<base58 program>", "lamports": 1795680, "data": "<hex>"}},
      "core": {"<asset base58>": {"owner": "<base58>", "frozen": false}},
      "tx": [{"ix": "list_item", "args": {"price": "40000", "listing_id": "7", "rail": 0}, "accounts": {"owner": "<base58>", "...": "..."}}],
      "signers": ["owner", "authority"],
      "expect": {"error": "ItemHeld", "code": 6069} } ] }
```

- Every key named in `keys` is the ed25519 key whose seed is SHA-256(`"noonfall-vector:" + name`); every other address is a PDA of those keys and the program id, so both sides derive the same addresses.
- `args` use the IDL's field names; integers above 2^53 and every u64 are decimal strings; byte arrays are hex.
- A success writes `"expect": {"after": {"<address>": {"lamports": n, "data": "<hex>"} or null for a closed account}, "core": {...}, "events": ["<base64 of the event, as in the 'Program data:' log line>"]}`. Accounts not named in `after` are unchanged.
- Core is not run by the fake (as today): `core` gives each asset's owner and frozen flag before and after, read by chain from the asset's plugins.
- A case the fake cannot model (compute units, rent changes outside the program) carries `"fakeSkip": "<why>"`.
- Families, one per task: `hygiene` (T-150), `items` (T-152), `carried` (T-154), `market` (T-156), `temple` (T-158), `heirs` (T-160), `bloodline` (T-162), `deal_v2` (T-164, P5), `gift` (T-166), `record_v3` (T-168), `lords` (T-170), `wallet_rail` (T-172).

**P3. Error numbers are fixed now (C6).** The program as built on main ends at 6067 (`AlreadyMigrated`). The M3 table (6068 to 6084) and the M4 table (6085 to 6104) are final in their order; the M4 block's "these move up" no longer applies. New errors follow from 6105 in the order this block lists them. A lane that needs another error asks the lead for its number before using it.

**P4. Version bytes (C6, T-071 as T-150 and T-151).** `Config`, `WalletRecord`, `RiftPool`, `PartyEntry` and `Membership` gain `version: u8` appended as their last field, value 1, written by the instruction that creates them (`initialize`, `roll_character`, `create_pool`, `enter_party` and `join_party`); `set_max_class` reallocs an older `Config` by one byte and writes 1. An account without the byte is version 0 and keeps working as today; nothing else is migrated. The server tells versions by data length, as `featuresOfConfig` already does for `Config`. Accounts that already carry `version` (Character v2, `Bell`, and every M3 and M4 account) keep theirs at the offset their tables give.

**P5. Deal v2 vectors (C10 M4, C20).** The v2 vectors are `docs/vectors/chain/deal_v2.json`, written by chain from the Rust program (T-164). Their shape is `docs/vectors/deal.json`'s, with every v1 case kept byte for byte, and each case and seed row gains `"deal": 1 or 2`, `"clan"` (0 to 4), `"called"` (bool), `"pact"` (0 to 3, the third `bloodline` draw's type, for a Beastfolk) and `"heart"` (0, or the 9 chips held for a Dragonkin as `[{"stat", "points"}]`). `docs/vectors/deal.json` (v1, sim's) stays as it is. `deal.rs`, `deal.ts` (T-165) and `deal.gd` (T-124) each build from C10 M4 with their own cases, and all three must pass `deal_v2.json` at the M4 joins.

**P6. Field numbers (C7).** `fields.json` numbers are unique and permanent: hypothermia 1, heat 2, blight 3, gloom 4, **forsworn 5, lodestone_pull 6, dark 7**; a new field takes the next free number. A death by a field is 49,152 + its number (C10). The chain and server build against these numbers today; sim's T-182 makes `fields.json` match.

**P7. The wallet rail and the season's Bell reaping (owner decision 12 and the Bell reaping decision, both of 2026-11-29; C5, C6, C14, C17).** An item asset may be listed for shards (as C17), for SOL or for USDC. The fee on SOL and USDC is 5% for every seller, paid to the treasury (Market and Fees); on shards it stays as C17 says. Goods (stacks) are listed for shards only.

- **`list_item(price, listing_id, rail)`**: `rail: u8` is appended (0 shards, 1 SOL, 2 USDC; anything else `WrongRail`). For rail 1 `price` is lamports, at least `MIN_PRICE_LAMPORTS`; for rail 2 it is USDC base units, a whole number of cents (`USDC_CENT`) and at least one cent (`PriceTooLow`). For rail 0 it is shards, for display, as before.
- **`Listing`, 131 bytes**: as C6 M3, plus `rail` u8 at 130. Rent (128 + 131) × 6,960 = 1,802,640 lamports.
- **`buy_item()`**, signed by the buyer, who pays the fees: accounts buyer, config, listing, asset, seller (the listing's seller; gets price − fee and the listing's rent), treasury (`Config.treasury`), items, Core program, system program; for rail 2 also the USDC mint, the buyer's, the seller's and the treasury's associated token accounts for it, and the token program. Checks: the listing's rail is 1 or 2 (`WrongRail`); for rail 2 the mint is `USDC_MINT` and each token account is the associated account of the named owner (`WrongMint`). fee = price × `WALLET_FEE_PCT` ÷ 100, rounded down, at least 1. Pays price − fee to the seller and the fee to the treasury, transfers the asset to the buyer through the transfer delegate, thaws it and closes the listing, in one transaction. Emits `ItemBought {asset, seller, buyer, rail, price, fee, listing_id}`. Nobody but the buyer signs: no server key can move an item (owner decision 6).
- **`settle_sale`** refuses a listing whose rail is not 0 (`WrongRail`). **`delist`** works for every rail. `ItemListed` gains `rail`.
- **`close_bell()`**, signed by the authority: accounts authority, config, bell. Refused unless the Bell is revealed (`BellNotRevealed`) and `bell_id + BELL_REAP_BELLS ≤ unix_timestamp ÷ 1,800` (`BellTooRecent`). Closes it, rent to the authority. Emits `BellClosed {bell_id, seed}`, so the seed stays in the program's log. The server sends it for every reapable Bell at the end of each season (its schedule), and keeps every seed in its database (`GET /api/bells/:id`), so every run stays verifiable.
- **Constants:** `WALLET_FEE_PCT` 5; `MIN_PRICE_LAMPORTS` 1,000,000; `USDC_CENT` 10,000; `USDC_MINT` (Pubkey, set at build time from `NOONFALL_USDC_MINT`; on devnet a test mint made by `deploy.ts`); `BELL_REAP_BELLS` 336 (a Bell is kept at least a week).
- **Errors:** 6105 `WrongRail`, 6106 `PriceTooLow`, 6107 `WrongMint`, 6108 `BellNotRevealed`, 6109 `BellTooRecent`.
- **Routes (C17):** `POST /api/characters/:asset/market` takes `"rail": "shards" | "sol" | "usdc"` (default `"shards"`; goods on another rail are 409 `rail`), with `price` in the rail's unit. `GET /api/market` takes `?rail=`, and each listing gains `"rail"`, with `price` and `fee` in its unit (lamports or USDC base units). `POST /api/market/:listing/buy` on a SOL or USDC listing takes `{"wallet", "request"}` and answers 200 `{"transaction"}`: `buy_item` for that wallet to sign, with any missing associated token account created in the same transaction at the buyer's cost. The listing reads `"sold"` once `ItemBought` is seen. The trade gate counts listings on every rail.
- **Marked shards (C14):** the registry marks an asset `railBought` once it is sold by `buy_item`. A `sale` or `assay` credit for an asset that was ever `railBought` is marked (`earned` 0), so it cannot pay the Tithe. No ledger entry is written for a SOL or USDC sale: no shards move.
- **Who builds it:** chain T-172 (`buy_item`, `close_bell`, the rail on `list_item` and `settle_sale`) with T-097's half T-156; net T-146 (routes, gate, marked shards) and T-173 (the transactions, the indexer, the reaping job, the test mint); client T-147 (prices by rail, the buy flow, the purse top-up prompt from C5 M3's `purse.mints`).

**P8. The absorb hold (C1, CR-010).** CR-010's text is the target now: an orb is absorbed when a delver it is open to touches it and holds INTERACT for 20 consecutive ticks; damage or moving off cancels the hold; events `absorb_start {slot, orb}` and `absorb_cancel {slot, orb, why: "damage" | "moved"}` beside `absorb`. Items stay pick-up by touch. Sim builds it in T-111; the client already draws it. CR-010 closes when T-111 lands.

**P9. The reference pilots (C1).** `game/sim/pilot.gd` and `pilot_run.gd` belong to the client lane and follow every rule of `game/sim/` (whole numbers, no engine calls, `tools/test-sim` passes), because their records feed logs, tests and bots.

- Frozen surface, used by sim's tests, net's bots and the client: `Pilot.record(sim, slot)`, `Pilot.row(sim)`, `Pilot.decide(sim, slot, patience, lead_ticks = 0)`, `Pilot.direct`, `Pilot.portal_after`, `Pilot.NEVER_DODGES`, `Pilot.DODGE_LEAD`, `PilotRun.play`, and `pilot_run.gd`'s command line and its summary line. A signature changes only by request.
- `Pilot.record` and `Pilot.row` (the simple bot of the golden run, `make_vectors.gd`, `floor_cost.gd` and offline play) keep their output byte for byte. Behaviour work goes into `Pilot.decide` (the reference pilot), whose outputs may change.
- The pilot cases now in `run_all.gd` move to `game/sim/tests/pilot_checks.gd` (client's) in sim's T-182; until then a pilot change keeps them passing. The Margin gate (`margin_clear.gd`, `margin_gate.gd`, `tools/test-margin.sh`) stays sim's and calls the pilot only through the frozen surface.

**P10. C1 M4 events, as the client found them (client's message of 2026-11-28 22:17).** `lamp` stays the event for the lamp rack and the oil kegs (T-117); every other device kind uses `device` with C1's `id`, `kind`, `state` and `slot`, the anvil's drop-hammer included (its warning and its strike). `break` carries `needed` and `broken` and is also sent for a failed Oath. `boss_state` carries the states C1 lists. The client draws every event from C1's table, and the world view's fallback (`world_view._on_m4_event`) covers any event not yet emitted.

**P11. Ids the art already uses for M4 kinds not yet written (C7, C8).** The sim names them so, which the client's art and sounds already carry: monsters `duke_veyran` (moves `rapier_thrusts`, `crimson_arc`, `mist_step`, `feast`, `heart`), `blood_thrall`, `old_hollowmaw` (`tongue_lash`, `rim_snap`, `disgorge`, `inhale`, `shelf_break`), `morrowgrim` (`rake`, `lope`, `dread_howl`, `shroud_of_doubt`, `doubts`, `rise`), `orc_warchief` and `orc_overlord` (`cleave`, `skull_splitter`, `war_cry`, `war_banner`, `loom`, `shaman_ward`); the Summon beasts `pact_ember_lynx`, `pact_tar_bear`, `pact_snow_hare`, `pact_slate_wolf`; essence actives `dread_howl`, `inhale`, `blood_mark`, `red_thirst`, `borrowed_blood`; the Words `word_stay`, `word_fall`, `word_burn`, `word_mend`; the senses `night_eyes`, `deep_nose`, `long_ears`, `trail`. A different id is a request.

**P12. The stand-in at each boundary.**

| Boundary | The lane builds against | Stand-in | Kept honest by |
|---|---|---|---|
| client to server | C4, C5, C15, C17 to C20 routes | The CityService mocks (`game/autoload/city_mock.gd`) and the OFFLINE MOCK pattern (`game/autoload/mock_chain.gd` for the Wallet), or a local server on the fake chain | `tools/test-city-live`, and the joins |
| server to program | C6, C10, C16, C20 and P2 to P7 | `server/src/chain/fake.ts`, extended by net from the contract while chain writes the Rust | `docs/vectors/chain/` (chain writes them from LiteSVM, net's fake must pass them) and `idl.test.ts` |
| server to sim | C3, C11, C13 | Recorded logs and result fixtures in `docs/vectors/` (and a hand-written C11 result in `server/test/` for a field no recorded log carries yet) | The headless re-run at the joins |
| client to sim | C1 events and views | The event names in C1 and P10, and the world view's fallback for events not yet emitted; logs recorded with `pilot_run.gd` from what is on main | The world checks and the joins |
| sim to the pilots | P9 | `Pilot.decide` as it is on main | The Margin gate at the joins |
| program to sim data | C7 numbers (P6), `races.json` and `stats.json` | The numbers in this block | The `cargo test` that reads `game/data/` |

**Code that must change**

- chain: T-150, T-152, T-154, T-156, T-158, T-160, T-162, T-164, T-166, T-168, T-170, T-172: each writes its family of P2.
- net: `server/test/chain/vectors.test.ts` (P2); T-151, T-153, T-155, T-157, T-159, T-161, T-163, T-165, T-167, T-169, T-171, T-173, T-146, and the moved T-174, T-175, T-176, T-177, T-178.
- sim: T-182 (P6, P9, P10), T-111 (P8), T-124 (P5).
- client: T-179 (the Wallet), T-180 and T-181 (P9), T-137 (the Wallet's `open_bloodline`, `set_heart` and `last_gift`), T-147 (P7).
- lead: T-183, T-184, T-185; T-186 writes M5's contracts the same way.

---

## C1. Simulation API (amended 2026-11-27)

File: `game/sim/sim.gd` (`class_name Sim`). The simulation is a pure object: no nodes, no floats, no engine physics, no clocks, no globals. The same script runs in the browser, in the desktop editor and headless on the server.

```gdscript
const SIM_VERSION := 2          # bump on ANY change that alters results (2 = character sheets)
const SPOILS_TICKS := 900       # the spoils window of a sealed rift

static func create(config: Dictionary) -> Sim
# config = {
#   "seed":  PackedByteArray (32 bytes),
#   "rift":  int   (rift number, see C7; 0 = training arena),
#   "party": Array of { "slot": int 0..4, "sheet": Dictionary (C9) }   # slot order, 1 to 5 entries
# }
# Returns null when the config, a member or a sheet holds a key not named here or in C9,
# or a sheet names an id that is not in the content data.

func step(inputs: PackedByteArray) -> void
# Advances exactly one tick. `inputs` holds 4 bytes per party member in slot order (C2).

func state_hash() -> PackedByteArray      # 32-byte SHA-256 of the canonical state (see below)
func is_over() -> bool                    # true once the run has ended (a sealed rift: when the spoils window closes)
func result() -> Dictionary
# { "outcome":   "running" | "clear" | "wipe" | "enrage" | "timeout",
#   "ticks":     int,    # the end tick: the tick the run stopped
#   "clearTick": int,    # the tick the warden fell, 0 if it did not; ranking and post_clear use this
#   "deaths":    int,
#   "bossHp":    int,
#   "delvers":   Array of C11 delver results, slot order,
#   "items":     Array of C11 item results }

func sheet_hashes() -> Array[PackedByteArray]   # one 32-byte sheet hash per slot (C9), for the log header
```

The config has no class field: there is one kind of run, and every delver is a character sheet.

**Clear tick and end tick.** In a sealed rift (C7 `kind` `"sealed"`) the warden's death sets `clearTick`, makes the outcome `"clear"`, and opens a spoils window of `SPOILS_TICKS` in which no monster acts. Orbs (held for the delver who landed the killing blow) and items held since their drop appear beside their owners and are absorbed or picked up by touch. The run ends, `is_over()` becomes true and `ticks` is set when the window closes. A wipe or an enrage has no spoils window and `clearTick` 0. Outside sealed rifts `clearTick` is the warden's death tick if the rift has one, else 0, and the run ends at the floor's timer (`"timeout"`, every living delver returns) or at a wipe.

Read-only views for presentation (never write to them): `tick: int`, `delvers: Array[Delver]`, `monsters: Array[Monster]`, `projectiles: Array`, `telegraphs: Array`, and `events: Array[Dictionary]`, which holds what happened during the last `step` (for example `{"type": "hit", "target": id, "amount": 14}`) so the client can play effects and sound. Positions are 16.16 fixed-point pixels: convert with `Fx.to_float` in presentation code only.

Events the character mechanics add (every event also carries `"tick"`):

| Event | Fields |
|---|---|
| `first_kill` | `slot`, `monster` (content id) |
| `xp` | `slot`, `amount`, `why`: `"first_kill"`, `"warden"`, `"lord"` or `"portal"` |
| `level` | `slot`, `level` (a new slot opens on this tick) |
| `orb` | `id` (entity id), `essence`, `colour`, `owner` (the only slot that can see and take it, or −1 for any), `x`, `y` |
| `absorb` | `slot`, `essence`, `colour`, `index` (the essence slot it filled) |
| `spoils` | `ticks` (the window's length) |
| `death` | `target` (slot), `cause` (content id of what killed); the existing event gains `cause` |

**Canonical state.** `state_hash()` hashes a little-endian stream of signed 64-bit integers in this order: sim version, tick, every generator stream's state, the next entity id, then delvers in slot order and every other entity in id order, each writing its fields in declaration order. Presentation data is never included. Any new field that affects results must be written to the stream by the lane that adds it. The sheet itself is pinned by its hash in the log header; what changes during a run (XP, level, first kills this run, filled essence slots, the death tick and cause, held spoils, the clear tick) is written to the stream.

**Determinism rules (sim lane, enforced by `game/sim/tests/`):** `int` only; no `float`, `Vector2`, `randi`, `RandomNumberGenerator`, `Time`, `hash()`, engine physics or signals inside `game/sim/`; iterate arrays in id order; every sort has a unique tie-break; randomness only through `game/sim/rng.gd`.

**Code that must change**

- sim: `sim.gd` takes the new config and refuses unknown keys (the `test_sim_config_keys` guard of the Never Sold note), drops `class` and `run_class`, replaces `loadout_hashes()` with `sheet_hashes()`, adds `clearTick`, `delvers`, `items` and the spoils window, and sets `SIM_VERSION` to 2. `delver.gd` replaces `from_kit` with `from_sheet` (stats from the sheet plus essence lines, weapon, passive and active from the class) and writes its new fields in `write_state()`. First kills, XP, levels inside the run, first-lesson orbs (from the sheet's `firstKills`) and absorption are new. `content.gd` replaces `kit()` and `loadout_hash()` (C7, C9). `pilot.gd` and the tests play Baseline sheets.
- client: `game/scenes/` builds the party from the sheets in `start` (C4) and plays the new events.

### C1 amendment of 2026-11-28 (M2): descents on the Bell

```gdscript
static func create(config: Dictionary) -> Sim
# A rift run (the training yard, a practice room, the slice's rift 2, a sealed pool attempt) is unchanged:
#   { "seed", "rift", "party" }
# A Bell descent (C12):
# { "seed":          PackedByteArray (32),  # the entry floor's seed, child(bell seed, "floor:<n>"): layout and spawns
#   "party_seed":    PackedByteArray (32),  # child(bell seed, "party:<party id>"): loot, crit and ai, this party's own
#   "floor":         int,    # the entry floor's number in floors.json (1 in M2)
#   "bell":          int,    # bell_id
#   "bell_offset":   int,    # the Bell tick at which the relay sent `start`; sim tick 0. 0 <= bell_offset < the floor's close_tick
#   "tether":        bool,   # true: the party starts together in slot 0's zone (every party in M2)
#   "rift_cooldown": int,    # bitmask: bit r set = rift number r may not open this Bell (C12)
#   "party":         as before }
# Exactly one of "rift" and "floor". A Bell descent holds all six Bell keys, a rift run none of them.

func step(inputs: PackedByteArray, stamps: PackedByteArray = PackedByteArray()) -> void
# `stamps` is this tick's stamp records (C13), salt first. Without it a step is the step of M1.
```

**Timing.** Sim tick k is Bell tick `bell_offset + k`. The floor closes at its `close_tick` (floors.json, Bell ticks), so the run's last tick is `close_tick − bell_offset`. Noonfall resolves at the start of that step, before movement and damage: every delver with 1 HP or more is returned alive with what it carries, no hit due on that tick lands, the outcome is `"timeout"` and `is_over()` becomes true (Noonfall and Extraction rule 4). It reaches into an open rift the same way, and no warden roll is made. A wipe still ends the run at once. *Choice:* the outcome keeps the name `"timeout"`, which every lane already reads; screens call it Noonfall.

**Streams.** In a Bell descent `layout` and `spawns` are seeded from the floor seed's children and `loot`, `crit:<slot>` and `ai` from `child(party_seed, "floor:<n>")` (C12), each with `Rng.stream` and `Rng.slot_stream` as now. A rift run keeps one seed for all of them. A salted tick re-seeds `loot` and each `crit:<slot>` on its first draw of that tick (C12).

**Read-only views** gain `bell`, `bell_offset`, `floor` (0 in a rift run), `close_tick` (the Bell tick at which the current floor closes, 0 in a rift run), `next_close_tick` (that of floors.json `next`, 0 if none) and `rift_now` (the number of the open rift the party is inside, 0 on the floor). The HUD's time left is `close_tick − (bell_offset + tick)`.

**Events** gain:

| Event | Fields |
|---|---|
| `noonfall` | `slots` (the living, returned) |
| `quake` | `rift` (content id), `ticks` (90) |
| `mouth` | `rift`, `x`, `y` |
| `rift_enter`, `rift_leave` | `rift` |
| `collapse` | `pulse`, `amount` |
| `channel_refused` | `rift`, `slots` (the living members barred by their `riftBells`, C9) |
| `claim` | `kind` (`"warden"`), `rift` (number), `opening`: the warden of an open rift has died in a Bell descent; `game/net/` sends the C4 `claim` on it |
| `warden_roll` | `rift`, `essence`, `relic`, `riftkey` (booleans), on the tick its stamp is applied |
| `stamp_ignored` | `kind`: a stamp the state did not allow (C13) |

**Result** gains `"bell"` (0 for a rift run), `"floor"` (the deepest floor reached), `"opening"` (`{"rift": "rimehollow", "quakeTick": 4629}` or `null`: the floor's scheduled opening as this copy drew it, which the server checks against its Bell record), `"rifts"` (`[{"rift": "rimehollow", "opening": 0, "enterTick": 6120, "clearTick": 9030, "rolls": {"essence": false, "relic": true, "riftkey": true} | null}]`, the open rifts the party entered), `"idle"` (any delver's C11 `idle`) and `"ignoredStamps"`; `clearTick` keeps its meaning (the first warden death of the run, 0 if none) and `delvers` follows C11 as amended.

**Canonical state.** After the tick the stream gains the Bell keys of the config (`bell`, `bell_offset`, `floor`, `tether` as 0 or 1, `rift_cooldown`; zeros in a rift run), then every field the M2 tasks add.

**Code that must change**

- sim: T-048 the Bell config and its refusals, `step(inputs, stamps)`, the private streams and the salt re-seed, Noonfall at the close tick, the views, `noonfall`, the result's `bell`, `floor` and `ignoredStamps`, and a `SIM_VERSION` bump. T-049 the floor's labels and starts (C12). T-052 the opening, `quake`, `mouth`, `rift_enter` and `rift_leave`, `collapse`, `claim`, `warden_roll` and the result's `opening` and `rifts`. T-055 `idle`.
- client: T-072 the clock from `close_tick`, `bell_offset` and `tick`, and Noonfall's moment from `noonfall`; T-076 the rift events; T-077 the result; T-078 the toll, the quake and Noonfall's cue from these events.
- net: T-059 builds the Bell config from `start` in `game/net/`, passes each TICK's stamps to `step` and sends `claim` on the event.

### C1 amendment of 2026-11-28 (M3): light, hunger, gear, finds and remains

The config keeps its keys, with `next_seeds` added by the C12 amendment; what is new arrives in the sheet (C9 as amended). `tether` is now the party's Tether for this Bell (C15): false for an untethered party of two or more, true for a Tethered party and for a solo delver.

Every delver starts every run, rift runs included, at 1,000 satiety, with its torches unlit, its two buttons as the sheet sets them and its gear at the sheet's `wear`. *Choice (hunger in the slice):* the slice's 700-satiety start in the North Warrens (Light and Hunger, slice section) is dropped. One start for every run, as T-080 says, so a pool attempt and a Bell descent feed alike.

**Read-only views** gain, per delver, `satiety`, `light` (the radius it sees by: 32 px unlit, 96 with a lit torch, plus VIS, T-080), `load` (0 light, 1 laden, 2 overloaded) and `buttons` (the two stacks' ids). The sim gains `lights` (every source: torches, flares, braziers, crystals, as `{x, y, radius}`), `ground` (items lying, `{id, item, x, y}`), `remains` (`{id, slot, x, y}`) and `summons` (`{id, owner, kind, x, y, hp}`). After a descent, `floor`, `close_tick` and `next_close_tick` hold the new floor's values.

**Events** gain:

| Event | Fields |
|---|---|
| `glint` | `monster` (entity id), `x`, `y`, `ticks` (its warning, at least 24): an attack began outside every light (Telegraphs and Fairness) |
| `light` | `slot` (or −1), `what` (`torch_lit`, `torch_out`, `flare`), `x`, `y` |
| `hunger` | `slot`, `state` (`fed`, `hungry`, `starving`) |
| `use` | `slot`, `item` (content id), `button` (1, 2, or 0 from the belt): a consumable used, on the tick its effect lands |
| `use_refused` | `slot`, `item`, `why` (`draught_wait`, `none_left`, `moving`) |
| `rummage` | `slot`, `button`, `item`: a rummage finished |
| `portal_ring` | `floor`, `ticks` (90): every living member stands in the ring |
| `descend` | `floor` (the new one), `close_tick`, `first` (the slots for whom it is that portal's first opening; each also gets `xp` with why `"portal"`) |
| `gear_change` | `slot`, `piece` (its sheet index), `done` (true when the 150 ticks end; false when broken or refused), `error` (the audit's code, or null) |
| `chest` | `id`, `x`, `y`, `mimic` (true when it is one) |
| `drop`, `pickup` | `id` (entity), `item` (content id), `x`, `y`; `pickup` adds `slot` |
| `remains` | `id`, `slot` (the dead), `x`, `y` |
| `take` | `slot`, `remains`, `item`: a 60-tick take finished |
| `wear` | `slot`, `piece` (sheet index, or entity id for a find), `state` (`fade` or `broken`) |
| `phial` | `slot`, `what` (`fill` or `open`), `essence`, `colour` |
| `summon`, `unsummon` | `id`, `owner` (a slot, or a monster's entity id), `kind` (content id) |

**Result**: each delver gains `goods` and `items` is amended (C11).

*Choice (the threat table's summon slots):* every living summon is its own entry in each monster's threat table, after the delvers, keyed by its entity id. Its damage adds threat to its own entry; a monster may choose it by the same rule, ties going to delvers by slot first and then to summons by id; its death removes its entry; wardens and floor lords skip summons. A delver's summon credits its owner with its kills, contribution and orbs, so "their damage counts as yours" (Gravefiend Essence) holds without moving threat onto the owner. Summoned monsters, such as the Gravefiend's thralls, give no drops, shards or XP.

**Canonical state** gains every field the M3 tasks add (satiety, light, wear counters, buttons, ground items, remains, summons, phials), written by the lane that adds it.

**Code that must change**

- sim: T-080 satiety, light, consumables, buttons and the rummage, with `glint`, `light`, `hunger`, `use`, `use_refused` and `rummage`; T-081 the portal ring and `descend`; T-082 and T-083 summons in the threat table, with `summon` and `unsummon`; T-084 the gear change and `gear_change`; T-085 chests and the ground, with `chest`, `drop` and `pickup`; T-086 remains, `take` and `wear`; T-087 `phial`. Each bumps `SIM_VERSION`.
- client: T-107 the dark mask from `light` and `lights`, glints with their direction, the hunger bar, the portal ring and the descent, chests, ground items and remains; T-104 the gear change channel and the wear states.
- net: T-091 `tether` from the party's Tether in the config `game/net/` builds.

### C1 amendment of 2026-11-28 (M4): rifts, lords, the Stele and bloodlines

The config keeps its keys. What is new arrives in the sheet (C9 M4: `blood`, `rites`, `marks`) and as stamps (C13 M4: `lord_wake`).

**Read-only views** gain `lords` (`{id, lord, x, y, hp, max, phase, reeling}` for each lord in this copy) and `devices` (`{id, kind, x, y, state}` for every device of the rift or floor the party is in), and per delver `curse_stage` (the Forsworn stage, 0 to 3), `raw` (Raw Mark ticks still to serve) and `beast` (its pact beast's summon id, or −1).

**Events** gain:

| Event | Fields |
|---|---|
| `device` | `id`, `kind`, `state` (`lit`, `out`, `spent`, `filled`, `shut`, `open`, `broken`, `used`), `slot` (or −1) |
| `stele` | `slot`, `favours` (rift id): an offering was laid and this copy's opening redrawn (C12 M4) |
| `stele_refused` | `slot`, `why` (`late`, `offered`, `ineligible`) |
| `rite` | `slot`, `rite`: a rite taken |
| `rite_refused` | `slot`, `rite`, `why` (`held`, `visit`, `cap`) |
| `lasting_mark` | `slot`, `mark`: earned on leaving the rift |
| `break` | `monster`, `points`, `needed`, `broken` (bool): a warden's break window (Ser Halrec's Oath) |
| `boss_state` | `monster`, `state` (`exposed`, `hallowed`, `thawing`, `cold`, `heart`, `loom`, `banner`), `ticks` |
| `lord_wake` | `lord`, `writ` (bool): the stamp was applied |
| `lord_rise`, `lord_leave` | `lord`, `id`, `x`, `y`; `lord_leave` has `lord` and `why` (`leash`, `scatter`, `noonfall`) |
| `toll` | `lord`, `amount`, `pct` (the fight's tolls so far, in percent of maximum health) |
| `reeling` | `lord`, `ticks` |
| `drum` | `id`, `left` (drums still standing), `window` (ticks left of the 2,700) |
| `raw_mark` | `slot`, `left`; with `left` 0 the stage has set |
| `word` | `slot`, `word` |
| `beast` | `slot`, `what` (`call`, `death`, `empower`, `sense`), `id` |
| `upgrade` | `slot`, `essence`, `index`: a rainbow orb replaced its normal version in place (C11 M4) |

The `claim` event gains `kind` `"chief"` with `floor`, when a hidden boss dies in a Bell descent (C13 M4). The Rimehollow's `brazier_lit` and `brazier_out` stay as they are, since the client plays them; every new device kind uses `device`.

**Result** gains `stele` (`{"slot", "tick", "favours"}` or null) and `lords` (`[{"lord": "morrowgrim", "riseTick": 6000, "killTick": 18400, "writ": true, "tolls": 25}]`, `killTick` 0 when it lived). `opening` is the opening as this copy drew it after any offering, and each `rifts[]` entry gains `"keyed": "lordstone"` or null. Each delver gains `rites`, `marks` and `rawServed`, and `items` gains regalia and lordstones (C11 M4).

**Canonical state** gains every field the M4 tasks add (device states, curse stacks, rites taken and the visit's rite, Raw Mark served, lords and their tolls, the Stele's use, beasts), written by the lane that adds it.

*Choice:* devices share one view and one event, told apart by `kind`, so each new rift adds data and no new event.

**Code that must change**

- sim: T-113 `devices` and `device`; T-114 `stele`, `stele_refused` and the result's `stele`; T-115 `curse_stage`, `break` and `lasting_mark`; T-116, T-117 and T-119 `boss_state`; T-117 `upgrade`; T-118 `rite`, `rite_refused` and `boss_state`; T-120 `drum` and the `chief` claim; T-121 `lords`, `lord_wake`, `lord_rise`, `lord_leave`, `toll`, `reeling`, the result's `lords` and `keyed`; T-122 the two lords; T-123 `raw` and `raw_mark`; T-124 `beast`; T-125 `word`. Each bumps `SIM_VERSION`.
- client: T-135, T-136 and T-137 draw and sound every new event.
- net: T-127 sends the `chief` claim from `game/net/` (C4 M4).

## C2. Input record

Four bytes per player per tick:

| Byte | Name | Meaning |
|---|---|---|
| 0 | `move` | 0 = none; 1 to 16 = direction, heading in angle units = (move − 1) × 16 |
| 1 | `aim` | 0 to 255, angle units |
| 2 | buttons low | bit 0 `ATTACK`, bit 1 `HEAVY_GUARD`, bit 2 `DODGE`, bit 3 `INTERACT`, bits 4 to 7 `SKILL_1` to `SKILL_4` |
| 3 | buttons high | bit 0 `ITEM_1`, bit 1 `ITEM_2`, bit 2 `SKILL_PAGE`, bit 3 `PING`, bits 4 to 7 reserved (0) |

Buttons are **held states**. The simulation detects presses itself (held now, not held on the previous tick). The client latches a tap that begins and ends between two sends, so that it appears held in the next record. Constants and helpers: `game/sim/sim_input.gd` (`class_name SimInput`).

The neutral record is `00 00 00 00`.

## C3. Merged input log (`.nfl`) and input hash (amended 2026-11-27)

One file per run. Written by the relay, read by the verifier.

Header (44 + 32 × players bytes):

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | magic `NFL1` |
| 4 | 2 | sim version, u16 little-endian |
| 6 | 1 | tick rate (30) |
| 7 | 1 | players (1 to 5) |
| 8 | 32 | seed |
| 40 | 2 | rift id, u16 little-endian |
| 42 | 1 | class, always 1 (OPEN) |
| 43 | 1 | reserved (0) |
| 44 | 32 × players | sheet hash of each slot (C9) |

*Choice:* byte 42 is kept and must be 1. Both parsers, the vectors and the pool account keep their offsets, and a log with any other value is refused. Logs of sim version 1 (SPEC kits) are no longer readable, which the version bump already says.

Body: groups of `[count: u8, 1 to 255][row: players × 4 bytes]`. A row is the C2 records of every slot in slot order for one tick; `count` is how many consecutive ticks used that same row. The number of ticks in the run is the sum of the counts.

**Input hash (a chain):** `h0 = SHA-256(header)`, then for every tick in order `hn = SHA-256(h(n−1) ‖ row n)` using the expanded rows. The run's input hash is the last value. An empty run's input hash is `h0`.

**Sheets:** the header stores sheet hashes, not sheets. The server writes the sheets beside the log as `<run id>.sheets.json` and passes that file to the verifier (C5). The sheet hash is defined in C9.

Implementations: `game/sim/nfl.gd` (`class_name Nfl`) and `server/src/net/nfl.ts`. Both must pass the shared vectors in `docs/vectors/`.

**Code that must change**

- sim: `nfl.gd` refuses a class byte other than 1 and names the slot hashes sheet hashes. `docs/vectors/` is regenerated with class 1 and the Baseline sheets of `baselines.json`: `vectors.json` holds `sheets` (canonical JSON and sheet hash) in place of `kits`.
- net: `nfl.ts` the same; `loadoutHash()` becomes `sheetHash(sheet)`, taking a sheet rather than a kit id.

### C3 amendment of 2026-11-28 (M2): header v2 and stamp records

**Header v2** (88 + 32 × players bytes):

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | magic `NFL2` |
| 4 | 2 | sim version, u16 LE |
| 6 | 1 | tick rate (30) |
| 7 | 1 | players (1 to 5) |
| 8 | 32 | seed: the entry floor's seed for a Bell descent, else the run seed |
| 40 | 2 | place, u16 LE: the entry floor's number when flag bit 0 is set, else the rift id |
| 42 | 1 | class, always 1 (OPEN) |
| 43 | 1 | flags: bit 0 Bell descent, bit 1 Tethered, bit 2 salted; bits 3 to 7 zero |
| 44 | 4 | bell id, u32 LE (0 unless a Bell descent) |
| 48 | 4 | bell offset, u32 LE (0 unless a Bell descent) |
| 52 | 32 | party seed (zero unless a Bell descent) |
| 84 | 4 | rift cooldown, u32 LE (C12; 0 unless a Bell descent) |
| 88 | 32 × players | sheet hash of each slot (C9) |

A party of 3 has a 184-byte header. Byte 43, reserved in v1, carries the flags. Writers write `NFL2` for every run once T-057 lands (practice and pool attempts with flags 0 and zero Bell fields); readers keep reading `NFL1`. `MAX_TICKS` stays 54,000 until floors 6 and deeper (M7).

**Body v2** is v1's groups `[count u8, 1 to 255][row]` plus **stamp groups** `[0][stamp record]` (C13). A count of 0 introduces one stamp record, which belongs to the first tick of the next row group; several may stand in a row, in order. A writer starts a new row group at every stamped tick. Salts are never written (C13).

**Input hash:** `h0 = SHA-256(header)`; for tick n, `hn = SHA-256(h(n−1) ‖ row n ‖ S n)`, where `S n` is tick n's written stamp records concatenated in order. A tick without stamps hashes exactly as in v1, so stamps change the hash only where they stand.

**Size.** A five-player Floor-1 run is at most 21,600 × 20 = 432,000 bytes of rows before run-length encoding, plus 3 bytes and the payload for each written stamp (9 for a warden roll, 5 for an absent mark).

**Code that must change**

- sim: T-048 `nfl.gd` reads and writes v2 and stamp records and hands each tick's stamps to `Sim.step`; `docs/vectors/` regenerated with v2 headers, plus one Bell vector with a `warden_roll` and an `absent` stamp.
- net: T-057 `nfl.ts` v2 and the relay writing it; T-059 stamp records in the body and the hash. (The chain takes the input hash as before, in `death_input_hash` and `post_clear`.)

## C4. Relay protocol (amended 2026-11-27)

WebSocket at `/ws?room=<code>&token=<token>` (the token comes from joining a room, C5).

Text frames are JSON control messages:

| Direction | Message |
|---|---|
| server → client | `{"t":"hello","room":"ABCD","slot":0}` |
| server → client | `{"t":"lobby","players":[{"slot":0,"name":"Brannoc","character":"<asset>","race":"dwarf","class":"vanguard","level":2,"ready":true}],"host":0}` on every change |
| client → server | `{"t":"ready","ready":true}`, `{"t":"start"}` (host only) |
| server → client | `{"t":"refused","reason":"..."}` when the host's `start` cannot go ahead (a character could not be locked); the room stays a lobby |
| server → client | `{"t":"start","runId":"...","simVersion":2,"seed":"<64 hex>","rift":1,"party":[{"slot":0,"character":"<asset>","sheet":{...C9}}],"lead":3}` |
| client → server | `{"t":"over","tick":1234,"outcome":"clear"}` when its simulation finishes (the end tick) |
| server → client | `{"t":"desync","tick":900}` when two clients report different hashes for a tick |
| server → client | `{"t":"end","runId":"...","ticks":1234,"reason":"over" \| "abandoned"}` |

The `kit` message is gone: a player's character is fixed when they join the room (C5), and `start` has no `class`.

Binary frames:

| Type byte | Direction | Layout | Size |
|---|---|---|---|
| `0x01` INPUT | client → server | `[01][tick u32 LE][4 bytes C2]` | 9 |
| `0x02` HASH | client → server | `[02][tick u32 LE][first 8 bytes of state_hash()]` | 13 |
| `0x03` TICK | server → client | `[03][tick u32 LE][players × 4 bytes][substituted mask u8]` | 6 + 4 × players |

Rules:

- **The lock comes first.** For a descent, when the host sends `start` the relay has every character locked with `begin_descent` (C6) through the chain hook (C5), then reads the sheets from the accounts and sends them in `start`. If any lock fails it sends `refused` and unlocks the others with `abandon_descent`. A practice room skips the lock and reads the sheets unlocked.
- The relay starts the clock when it sends `start`. Tick N closes at `t0 + N × 1000 ÷ 30` ms (integer division). **The relay never waits for a client.**
- At each close, a slot's record is the latest `INPUT` it sent since the previous close. With none, the relay repeats the slot's last `move`, `aim` and held buttons for at most 6 ticks, then uses the neutral record, and sets that slot's bit in the substituted mask.
- The `tick` field of `INPUT` is the tick the client believes it is aiming at. In version 1 the relay ignores it (latest input wins); it is reserved for scheduled input lead.
- Clients step their simulation only from `TICK` frames, in order. They send `HASH` every 30 ticks and on the last tick.
- A solo run goes through the relay too, so the server clock paces every run.
- When every connected client has sent `over` for the same tick, the relay closes the log and hands it to the verifier.
- **Pulling the plug is not an exit.** When no slot of a descent is connected, the relay closes every remaining tick up to the rift's `time_limit` (plus `SPOILS_TICKS` for a sealed rift) at once, with neutral rows and every substituted bit set, then closes the log with reason `abandoned`. The re-run of that log is the descent's result (C11). A practice room may close at once.

**Code that must change**

- net: `protocol.ts` (lobby players, `refused`, `start` without `class` and with sheets, no `kit` message), `relay.ts` (the lock before `start` through `beginDescent`, sheets in `start`, the neutral fill to the time limit), `rooms.ts` (players carry a wallet and a character instead of a kit).
- client: the lobby scene shows characters, not kits, and handles `refused`.

### C4 amendment of 2026-11-28 (M2): Bell rooms, stamped TICK frames and claims

| Direction | Message |
|---|---|
| server → client | `lobby` gains `"bell": 987654` (null for a rift room) and `"gate": {"opens": <unix s>, "closes": <unix s>}` (null for a rift room) |
| server → client | A Bell descent's `start`: `{"t":"start","runId":"...","simVersion":14,"seed":"<floor seed, 64 hex>","partySeed":"<64 hex>","floor":1,"bell":987654,"bellOffset":7200,"tether":true,"riftCooldown":0,"salted":true,"party":[...],"lead":3}`. It has no `rift`. A rift run's `start` is unchanged and has none of these keys |
| client → server | `{"t":"claim","kind":"warden","rift":1,"opening":0,"tick":9031}` when the client's simulation emits the C1 `claim` event; `tick` is the tick it saw and is only logged |
| server → client | `{"t":"refused","reason":"gate"}` when the host starts a Bell room outside its gate; the room stays a lobby, bound to the next Bell |

**TICK frame:** `[03][tick u32 LE][players × 4 bytes][mask u8]`, then `[salt: 4 bytes]` if mask bit 6 is set, then `[n u8][n stamp records]` (C13) if mask bit 7 is set. Mask bits 0 to 4 are the substituted slots as before and bit 5 is zero, so a frame with bits 5 to 7 clear is exactly the M1 frame. Size: 6 + 4 × players, plus 4 with a salt, plus 1 and the records with stamps.

Rules:

- **Bell rooms.** A room made with `bell` (C5) is a party post for that Bell. Its `start` goes ahead only while the gate is open (C12); rooms whose members are all ready when the gate opens are started at the gate, in the order they were made. The lock still comes first. `bell_offset` is the Bell tick at which the relay sends `start`, so a lock that confirms in the gate's last seconds may give an offset a little past 8,999; the gate is checked when the start is asked for.
- **The end.** A Bell descent's ticks run to `close_tick − bell_offset` (C12). Every client sends `over` there, and the neutral fill of a party that pulled the plug runs to it.
- **Stamps** (C13): a salt on every tick of a salted run; one `warden_roll` per rift and opening, on the next tick the relay closes after the first `claim` for it; `absent` when a slot crosses 90 silent ticks and when it sends again. A claim in a practice room or a pool attempt is ignored, and so is any claim after the first for the same rift and opening.
- **Catch-up** (T-012) replays the frames as sent, salts and stamps included.

**Code that must change**

- net: T-057 `start` with the Bell keys and the end at the close tick; T-059 salts and stamps in TICK frames, `claim`, `absent` from the relay's absent mark, and in `game/net/` the Bell config, the stamps passed to `Sim.step` and `claim` sent on the event; T-062 Bell rooms, `refused` `"gate"` and a party carried to the next Bell.
- client: T-072 the lobby shows the room's Bell and the gate's countdown.

### C4 amendment of 2026-11-28 (M3): the Tether and the next floor's seed

| Direction | Message |
|---|---|
| server → client | `lobby` gains `"tether": false`, true once the leader has bought the Tether for this Bell (C15) and always true in a solo room |
| server → client | a Bell descent's `start` gains `"nextSeeds": ["<64 hex>"]` (C12 as amended), and its `tether` is the room's |

A rift run's `start` is unchanged. A pool attempt is Tethered (the party starts together at the rift's entrance) and needs no scroll.

**Code that must change**

- net: T-091 `lobby` and `start` with `tether` and `nextSeeds`.
- client: T-105 the Tether on the party board and in the lobby.

### C4 amendment of 2026-11-28 (M4): writs and the chief's claim

| Direction | Message |
|---|---|
| server → client | `lobby` gains `"writs": ["morrowgrim"]`: the lords the room holds a writ for on its Bell (C15 M4); `[]` for a rift room |
| client → server | `{"t":"claim","kind":"chief","floor":2,"tick":13020}` when the client's simulation emits the C1 `claim` event with kind `chief` |

Rules: the relay stamps each `lord_wake` on the first tick it closes, after the salt and before any other written stamp (C13 M4). One chief roll per floor per run: later chief claims are ignored, and so is a chief claim in a rift room.

**Code that must change**

- net: T-127 `writs` in `lobby`, the `lord_wake` stamps on the first tick, and the `chief` claim (the relay, and `game/net/` sending it).
- client: T-136 the writs in the lobby.

## C5. Server HTTP API and the headless verifier (amended 2026-11-27)

JSON over HTTP, same origin as the web build. The net lane owns `server/src/index.ts` and its router; routes marked *chain* are answered by functions in `server/src/chain/hooks.ts`, which `index.ts` calls the way it already calls `handlePoolRequest`.

| Method and path | Body | Response | Lane |
|---|---|---|---|
| `POST /api/session` | `{"wallet", "message", "signature"}` | `{"session": "<64 hex>", "expires": <unix s>}`, or 401 | chain |
| `POST /api/rooms` | `{"rift": 1, "character": "<asset>", "practice": false}`, with the session | `{"code": "ABCD", "slot": 0, "token": "..."}`, or 401 / 403 / 409 | net |
| `POST /api/rooms/:code/join` | `{"character": "<asset>"}`, with the session | `{"slot": 1, "token": "..."}` or 401 / 403 / 404 / 409 (full, started, character not playable) | net |
| `GET /api/rooms/:code` | | `{"code", "state": "lobby" \| "running" \| "ended", "rift", "practice", "players": [...], "host", "runId"}` | net |
| `GET /api/runs/:id` | | `{"status": "pending" \| "verified" \| "rejected" \| "void", "result", "inputHash", "stateHash", "reason", "tx", "sheets", "records"}` | net |
| `GET /api/wallets/:wallet` | | `{"wallet", "living": "<asset>" \| null, "characters": ["<asset>", ...], "deaths": 0}`, oldest character first | chain |
| `POST /api/characters/roll` | `{"wallet": "<base58>"}` | `{"transaction": "<base64>", "asset": "<base58>"}` for the wallet to sign, or 409 (a living character) | chain |
| `POST /api/characters/:asset/reveal` | | 202 `{"state": "rolled" \| "dealt", "tx": "<signature>" \| null}` | chain |
| `GET /api/characters/:asset` | | the character view below, or 404 | chain |
| `GET /api/characters/:asset/metadata.json` | | the Metaplex metadata JSON below | chain |
| `GET /api/characters/:asset/portrait.png` | | `game/assets/sprites/ui/portrait_<race>_<class>.png` (C8), or a sealed-door image before the class | chain |
| `POST /api/characters/:asset/class` | `{"class": "vanguard", "name": "Brannoc", "look": 2}` | `{"transaction": "<base64>"}` for the owner to sign, or 400 / 409 | chain |
| `POST /api/characters/:asset/train` | `{"spend": {"BON": 3}}` | `{"transaction": "<base64>"}` for the owner to sign, or 400 / 409 | chain |
| `GET /api/pools` | | `[{"id", "rift", "class", "band", "entryLevel", "levelCap", "bestGrade", "partySize", "entryLamports", "closesTs", "parties", "state"}]` | chain |
| `GET /api/pools/:id` | | pool, standings and payouts | chain |
| `POST /api/pools/:id/enter` | `{"room": "ABCD", "wallet": "<base58>", "character": "<asset>"}` | `{"transaction": "<base64>"}` for the wallet to sign, or 409 (the program would refuse it) | chain |
| `GET /api/health` | | `{"ok": true, "simVersion": 2}` | net |

**Sessions.** A room route acts for a wallet, so it needs proof that the caller holds it: the header `authorization: Bearer <session>`. The wallet signs (ed25519 `signMessage`) exactly the text `Noonfall sign-in\nwallet: <base58>\nissued: <unix seconds>\nnonce: <32 hex>`; `signature` is base58. The server accepts it when `issued` is within 300 s of its clock and the nonce is new, and the session lasts 12 hours. Routes that only build a transaction need no session: the wallet's signature on the transaction is the proof. *Choice:* without this, anyone could join a room with someone else's character and walk it to its death.

**Rooms take characters.** `name` is gone: a player's name is their character's. The server refuses a character that the session's wallet does not own (403), that is not alive or is in a descent (409), and, for a room that plays a pool, one outside the pool's band (409). `"practice": true` makes a practice room: nothing is locked or written. `GET /api/runs/:id` adds `sheets` (the C9 sheets in slot order, so anyone can re-run the log), `result.clearTick`, `result.delvers` and `result.items` (C11), and `records`, the signatures of the `record_descent` or `abandon_descent` transactions sent for it.

**The character view** (`GET /api/characters/:asset`), decoded from the account (C10) by the server, which only reads:

```json
{ "asset": "<base58>", "owner": "<base58>", "index": 0, "state": "rolled" | "dealt" | "alive" | "descent" | "dead",
  "race": "dwarf", "class": "vanguard", "name": "Brannoc", "look": 2, "level": 2, "xp": 3,
  "trainingUnspent": 30, "trainingSpent": 0, "stats": {"BON": 14, "...": 0},
  "attuned": "cold", "warded": "poison", "zone": "south",
  "essences": [{"slot": 0, "id": "goblin", "colour": "green", "grade": 9, "rated": 9}],
  "firstKills": ["goblin", "goblin_slinger", "razorhound"],
  "bellsEntered": 1, "descents": 1, "deepestFloor": 1,
  "roll": {"commitSlot": 0, "hashSlot": 0, "creationSeed": "<64 hex>", "recommits": 0},
  "descent": null, "death": null,
  "sheet": { "...": "C9" }, "sheetHash": "<64 hex>" }
```

`race`, `class`, `attuned`, `warded` and `zone` are `null` until dealt or chosen; `sheet` and `sheetHash` are `null` until the class is chosen. `descent` is `{"id": "<16 hex>", "since": <unix s>}` while locked. `death` is `{"slot", "inputHash", "tick", "cause": "<content id>"}`.

**The metadata JSON** (what the Core asset's `uri` points at; C10):

```json
{ "name": "Brannoc", "symbol": "NOONFALL",
  "description": "A Dwarf Vanguard of level 2, soulbound to its wallet.",
  "image": "<origin>/api/characters/<asset>/portrait.png",
  "external_url": "<origin>/#character=<asset>",
  "attributes": [ {"trait_type": "Race", "value": "Dwarf"}, {"trait_type": "Class", "value": "Vanguard"},
                  {"trait_type": "Level", "value": 2}, {"trait_type": "State", "value": "Alive"},
                  {"trait_type": "Essences", "value": "Goblin (green), Razorhound (red)"} ],
  "properties": { "category": "image", "files": [ {"uri": "<origin>/api/characters/<asset>/portrait.png", "type": "image/png"} ] } }
```

Before the deal the name is `Unrevealed delver`. A dead character's `State` is `Fallen`, with `Fell to` (the cause's name) and `Died at tick`. Served with `cache-control: max-age=60`.

**The reveal crank.** The server sends `reveal_character` itself, as fee payer: when the client calls `POST /api/characters/:asset/reveal` after its roll transaction confirms, and from a sweep every 10 s over the program's accounts filtered on the `state` byte (offset 76, value 0, C10). The same sweep sends `recommit_character` for any roll whose reveal window has passed.

**Headless verifier.** The server runs:

```
godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --sheets run.sheets.json --out result.json
```

`run.sheets.json` is a JSON array of C9 sheets in slot order. `resim.gd` refuses (`{"error": ...}`, exit 1) when a sheet's hash differs from the header's. It writes:

```json
{ "simVersion": 2, "ticks": 5400, "clearTick": 4500, "outcome": "clear", "deaths": 0, "bossHp": 0,
  "inputHash": "<64 hex>", "stateHash": "<64 hex>", "hashes": ["<16 hex>", "..."], "ignoredRows": 0,
  "delvers": [ "...C11" ], "items": [ "...C11" ] }
```

`hashes` holds the first 8 bytes of the state hash at ticks 30, 60, 90 and so on, and at the last tick. Exit code 0 means the file was replayed; a malformed file exits 1 with `{"error": "..."}`.

**Verdicts.** The relay's log is authoritative: whatever it re-runs to is what each character gets.

| Status | When | Ranks in a pool | Chain |
|---|---|---|---|
| `verified` | The re-run replayed, the outcome and end tick match what the clients reported, and every periodic hash matches | yes | `post_clear` (a pool run that cleared, `ticks` = `clearTick`), then `record_descent` for every delver |
| `rejected` | The re-run replayed but disagrees with the clients (a desync, different claims, no claim at all, an idle member) | no | `record_descent` for every delver: deaths stand |
| `void` | The re-run could not replay the log (a bad log, a sim version or input hash mismatch, a crash, a timeout, a relay fault): the fault is ours | no | `abandon_descent` (authority) for every delver: nothing changes |

A practice run gets the same statuses and sends nothing to the chain.

**The seam in `server/src/chain/hooks.ts`** (chain lane), called by the net lane:

| Function | Called by | Does |
|---|---|---|
| `handlePoolRequest(req, res, url)` | `index.ts` | answers `/api/pools` (as now, plus `POST /api/pools/:id/enter`) |
| `handleCharacterRequest(req, res, url)` | `index.ts` | answers `/api/session`, `/api/wallets/*` and `/api/characters/*` |
| `sessionWallet(req): string \| undefined` | `index.ts` (room routes) | the wallet of a valid session |
| `checkCharacter(wallet, asset, band?): Promise<CharacterView>` | `rooms.ts` | the view if the wallet owns a playable character (and it is in band); throws a refusal with its HTTP status otherwise |
| `beginDescent({runId, rift, poolId?, characters}): Promise<Sheet[]>` | `relay.ts`, before `start` | sends `begin_descent` for each character, waits for confirmation, and returns the sheets read after it, in slot order |
| `onRunVerified(run): Promise<string[]>` | `verify.ts`, for `verified` and `rejected` | `post_clear` when `run.ranks`, then `record_descent` for every delver (C11); returns the signatures |
| `onRunVoid(run): Promise<string[]>` | `verify.ts`, for `void` | `abandon_descent` for every locked character |

`VerifiedRun` gains `ranks: boolean`, `rift`, `practice`, `clearTick`, `delvers` and `items` (C11) and `sheets`; each player gains `character` and keeps `wallet`.

**Code that must change**

- net: `index.ts` dispatches the chain routes and checks sessions on room routes; `rooms.ts`, `relay.ts`, `runs.ts` (players with wallet and character, `practice`, the sheets file, status `void`, `records`), `verify.ts` (`--sheets`, the three verdicts, `onRunVerified` for `rejected` too, `onRunVoid`), `content.ts` (no kits). Server tests follow.
- chain: `hooks.ts` gains the functions above; new files in `server/src/chain/` for sessions, the character view, the sheet (C9), the metadata JSON, transaction builders for `roll_character`, `choose_class`, `train` and `enter_party` / `join_party`, the reveal crank and the descent calls. `pools.ts` accepts class 1 only.
- sim: `resim.gd` takes `--sheets` and writes `clearTick`, `delvers` and `items`.
- client: `api.gd` sends the session header; screens for the roll, the reveal, the class, training and the epitaph call the Wallet autoload (C10).

### C5 amendment of 2026-11-28 (M2): Bells, shards, logs and history

| Method and path | Body | Response | Lane |
|---|---|---|---|
| `GET /api/bells/next` | | `{"bell": 987654, "ts": <unix s of the ring>, "gate": {"opens", "closes"}, "commitment": "<64 hex>", "floors": [{"floor": 1, "closeTick": 21600, "closesTs": <unix s>}]}`; the Bell whose gate is open, else the next | net (T-057) |
| `GET /api/bells/:id` | | `{"bell", "ts", "commitment", "revealed": false, "seed": null, "openings": null, "tx": {"commit": "<signature>" \| null, "reveal": "<signature>" \| null}}`; after the reveal `seed` is the 64-hex seed and `openings` is `[{"floor": 1, "rift": "rimehollow" \| null, "quakeTick": 4629 \| null}]` | net (T-058) |
| `GET /api/bells/:id/parties` | | `[{"code", "leader", "level", "players", "ready"}]`: that Bell's open party posts, oldest first | net (T-062) |
| `POST /api/rooms` | also `{"bell": 987654, "character": "<asset>"}`, with no `rift`: a party post for the current Bell (gate open) or the next one | as before, or 409 `{"error": "gate"}` for any other Bell | net (T-062) |
| `GET /api/rooms/:code` | | gains `"bell"` (null for a rift room) | net |
| `GET /api/runs/:id` | | gains `"bell"`, `"bellOffset"`, `"floor"`, `"salted"`, and `result` as in C1 and C11 | net |
| `GET /api/runs/:id/log` | | the `.nfl` bytes (`application/octet-stream`), kept compressed for as long as any of the run's characters exists; 404 until the run has ended | net (T-061) |
| `GET /api/characters/:asset/shards` | | `{"asset", "balance": 4210, "entries": [{"runId", "source": "drop", "amount": 4210, "ts"}]}`, newest first; answered by `index.ts` before it hands `/api/characters/*` to the chain | net (T-063) |
| `GET /api/characters/:asset/history` | | `{"asset", "events": [{"event": "CharacterRolled", "signature", "slot", "ts", "data": {...}}]}`, oldest first, from the indexer | chain (T-069) |
| `GET /api/epitaphs` | `?limit=50&before=<cursor>` | `{"epitaphs": [{"asset", "name", "race", "class", "level", "cause", "tick", "inputHash", "diedTs"}], "next": "<cursor>" \| null}`, highest level first, then the most recent death | chain (T-069) |

The character view gains `"curses"`, `"portals"`, `"riftBells"` and `"lastBell"` (C10 as amended). In M2 every shard entry has source `drop` and the key (run id, asset), so a retry credits once; the ledger itself is C14 (M3). Practice runs and `void` runs credit nothing.

**The verifier with the Bell seed:**

```
godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --sheets run.sheets.json [--bell-seed <64 hex>] --out result.json
```

`--bell-seed` is required for a Bell descent. `resim.gd` checks the header's seed against `child(bell seed, "floor:<n>")` and its party seed against `child(bell seed, "party:<slot-0 asset>")`, derives each tick's salt, checks every `warden_roll` against its derivation (C13), and refuses (`{"error"}`, exit 1) on any mismatch. The server passes the seed it derives from its secret; after the reveal anyone passes the published one. The output gains the C1 keys `bell`, `floor`, `opening`, `rifts`, `idle` and `ignoredStamps`, and the C11 delver keys. Before the re-run the server checks the header's Bell, offset and rift cooldown against its own record, and after it the output's `opening`; a mismatch is `void`, because the fault is ours.

**Verdicts.** A staked run whose result has `idle` true is `rejected`, as "an idle member" already was. `VerifiedRun` gains `bell` (0 for a rift run), `bellOffset`, `floor` and the C11 delver keys.

**The seam** gains:

| Function | Called by | Does |
|---|---|---|
| `commitBell(bellId, commitment): Promise<string>` | net's seed scheduler (T-058), no later than the ring of the Bell before | sends `commit_bell` (C6); returns the signature |
| `revealBell(bellId, seed): Promise<string>` | the same, at the reveal time (C12) | sends `reveal_bell` |
| `beginDescent({runId, rift?, floor?, bell?, poolId?, characters})` | as before; a Bell descent passes `bell` and `floor` and no `rift` | migrates any v1 character first (C10), then locks |

**Code that must change**

- net: T-060 the tables behind these routes (Bells and their rift record, rooms, runs, shard entries); T-057 `/api/bells/next`; T-058 `/api/bells/:id`, the commitment schedule, the record checks and `--bell-seed` from the secret; T-061 the log route and its retention; T-062 Bell rooms and `/api/bells/:id/parties`; T-063 the shards route; T-064 `idle` and the contribution floor in the verdict.
- chain: T-066 `beginDescent` with the migration and DescentRecord v2 from `VerifiedRun`; T-067 `commitBell` and `revealBell`; T-069 history and epitaphs; T-070 batching inside `beginDescent` and `onRunVerified`.
- sim: T-048 `resim.gd --bell-seed` and its checks.
- client: T-072 the next Bell; T-077 the shard balance and the character's new state.

### C5 amendment of 2026-11-28 (M3): items, purses, heirs and the city's seam

| Method and path | Body | Response | Lane |
|---|---|---|---|
| `GET /api/items/:asset` | | the item view below, or 404 | chain (T-100) |
| `GET /api/items/:asset/metadata.json` | | the item metadata JSON below | chain (T-100) |
| `GET /api/items/:asset/image.png` | | the icon from `game/assets/sprites/icons/` (C8): `eq_<family>_t<tier>.png` for a weapon and `eq_<pattern>_t<tier>.png` for other equipment (`eq_leather_armour` for leather), `relic_<number>.png` (`relic_unknown.png` until a secret relic is appraised), `essence_phial.png`, and `riftkey.png`, which the client lane adds (T-106) | chain (T-100) |
| `GET /api/items/collection.json` | | the collection's metadata (`uri` of `create_item_collection`, CR-009) | chain (T-100) |
| `GET /api/wallets/:wallet` | | gains `"items"` (the item assets it owns, from the indexer), `"owed"` (`[{"address", "id", "tier", "needed"}]`) and `"purse"` (`{"address", "lamports", "mints"}`, `mints` being how many relic-sized mints it can pay) | chain (T-100, T-095) |
| `POST /api/wallets/:wallet/purse` | `{"lamports": 50000000}` | `{"transaction"}`: a system transfer from the wallet to its purse, for it to sign | chain (T-095) |
| `POST /api/wallets/:wallet/purse/withdraw` | `{"lamports"}` | `{"transaction"}` of `withdraw_purse`, or 400 when it would leave the purse under its rent | chain (T-095) |
| `POST /api/characters/:asset/heir` | `{"heir": "<base58>"}` | `{"transaction"}` of `name_heir` for the owner to sign; 403 `{"error": "heir_wallet"}` for another wallet while C19's switch is off; 409 in a descent | chain (T-099) |
| `POST /api/characters/:asset/surrender` | `{"name": "<its name, typed>"}` | `{"transaction"}` of `condemn_character` with cause surrender, signed by the authority, for the owner to sign; 400 when the name differs | chain (T-098) |
| `GET /api/characters/:asset` | | the view gains `"heir"` (base58: the owner's wallet when none is named), `"parent"` (the dead character whose heir rolled it, or null), `"deletions"`, `"titheYear"`, `"titheDeferred"` (bool), `"titheDeferrals"` and `"carried"` (the item assets frozen for its descent) | chain (T-096, T-098, T-099) |

**City routes** (C14, C15, C17, C18, C19) are answered by the net lane's `server/src/city/`. `index.ts` hands it `/api/city/*`, `/api/market*`, `/api/economy/*`, `/api/rooms/:code/tether` and these sub-paths of `/api/characters/:asset/`: `shards`, `city`, `loadout`, `buy`, `sell`, `appraise`, `search`, `repair`, `salvage`, `vault/*`, `heirloom`, `inheritance*`, `finds/*`, `temple/*`, `guild/*`, `tithe*` and `market*`. The rest of `/api/characters/*` goes to the chain as before.

**The item view** (`GET /api/items/:asset`):

```json
{ "asset": "<base58>", "owner": "<base58>", "kind": "equipment", "id": "body", "pattern": "mail", "tier": 2,
  "number": 12, "name": "Mail body II", "wear": 342, "durability": 400, "repairs": 1, "fade": 100,
  "state": "free" | "carried" | "listed" | "guild" | "burnt", "heirloom": false, "appraised": false,
  "origin": {"character": "<asset>", "descent": 3, "place": 1, "runId": "<16 hex>", "bell": 987654, "minted": <unix s>} }
```

A relic's `number` is its catalogue № and it has no `pattern`; a phial adds `essence` and `colour`, a riftkey `rift`. `wear`, `repairs`, `fade`, `state`, `heirloom` and `appraised` come from the registry (C16) through `registryRow`; the rest from the asset.

**The item metadata JSON**: `name`, `symbol` `"NOONFALL"`, `description` (for example "A tier-2 mail body found by Brannoc on Floor 2. Wear 342 of 400, repaired once."), `image`, `external_url` (`<origin>/#item=<asset>`), and `attributes` Kind, Tier, Pattern (or Relic №, Essence and Colour, or Rift), Wear, Repairs, Found by, Descent and State. Served with `cache-control: max-age=60`, so wallets and marketplaces show the live wear. A burnt item keeps its last values with State `Burnt`.

**The seam** in `server/src/chain/hooks.ts` gains (called by net):

| Function | Called by | Does |
|---|---|---|
| `onRunVerified(run, actions)` | `verify.ts`, after `settleRun` | as before, with each delver's item actions (C11, C16) in its `record_descent` |
| `deleteEssence(asset, slot, key)` | temple (T-091) | `delete_essence`; resolves with the signature or rejects with the program's error |
| `cureCurses(asset, stacks, key)` | temple (T-091) | `cure_curses` |
| `recordTithe(asset, year, amount, deferred)` | Tithe (T-092) | `record_tithe`; a retry that meets `TitheOutOfOrder` with that year written reads as done |
| `condemn(asset)` | Tithe (T-092) | `condemn_character` with the Tithe as the cause |
| `listItemTx(owner, asset, character, price, listingId)` | market (T-094) | builds `list_item`, signed by the authority, for the owner to sign |
| `settleSale(asset, buyerWallet, listingId)` | market (T-094) | `settle_sale`; done once the listing account is gone and the buyer owns the asset |
| `delist(asset)` | market (T-094) | `delist` by the authority |
| `releaseItem(asset, toWallet)` | bank (T-090) | `release_item` from Guild custody |
| `burnItem(asset, returnTo)` | bank (T-090) | `burn_item` for a forfeit (the authority alone) |
| `ownerBurnTx(owner, asset, why)` | Assay House (T-089), forge (T-093) | builds `burn_item` for a sale or a salvage, for the owner to sign |
| `purseLamports(wallet)` | registry (T-093) | the purse's balance, so owed finds go into the wallet's next record when it can pay |

and the net lane's `server/src/city/` exports (called by chain):

| Function | Called by | Does |
|---|---|---|
| `loadoutOf(asset): Promise<{items, assets}>` | `sheetOf` and `beginDescent` (T-096) | the C9 `items` of the character's next descent and, in sheet order, the item assets to freeze |
| `registryRow(asset)` | the item view (T-100) | the registry row (C16), or null |
| `onCharacterDied(asset, cause, signature)` | the indexer (T-069, T-098), for a death written without a run | starts the estate (C19) |
| `onItemEvent(event)` | the indexer (T-095, T-097) | `ItemMinted`, `ItemOwed`, `ItemListed`, `ItemSold`, `ItemDelisted`, `ItemReleased` and `ItemBurnt` into the registry and the listing board |

`verify.ts` calls `settleRun(run)` (net: T-088 for the ledger, T-093 for the registry) after the verdict and before `onRunVerified`. It writes the run's ledger entries (C14) and registry rows and returns the item actions. A `void` run calls neither.

**Code that must change**

- chain: T-100 the item routes, the collection's metadata and the wallet view's `items` and `owed`; T-095 the purse routes; T-099 the heir route and the view's `heir` and `parent`; T-098 `deleteEssence`, `cureCurses`, `recordTithe`, `condemn` and the surrender route; T-097 `listItemTx`, `settleSale` and `delist`; T-096 `onRunVerified` with actions, `beginDescent` with `loadoutOf`, `releaseItem`, `burnItem` and `ownerBurnTx`.
- net: T-088 the dispatch of the city paths and the ledger half of `settleRun`; T-093 `registryRow`, `onItemEvent` and the item actions; T-089 `loadoutOf`; T-090 `onCharacterDied`.
- client: T-106 the wallet's items and purse; T-102 the heir; T-108 a surrender and its epitaph.

### C5 amendment of 2026-11-28 (M4): bloodlines, gifts, lords and the ladder

| Method and path | Body | Response | Lane |
|---|---|---|---|
| `POST /api/characters/:asset/bloodline` | | `{"transaction"}` of `open_bloodline` (C20) for the owner to sign; 409 when the account exists | chain (T-130) |
| `POST /api/characters/:asset/heart` | `{"set": "body" \| "mind" \| "spirit"}` | `{"transaction"}` of `set_heart`, preceded in the same transaction by `open_bloodline` when the account is missing; 400 for another race or a v1 deal; 409 in a descent | chain (T-130) |
| `GET /api/characters/:asset` | | the view gains `"blood"` (C9 M4's form, plus `"rawTicks"` and `"beastBells"`), `"rites"` and `"marks"` (ids), and `"gift"` (`{"giver", "id", "colour"}` when it was born holding a Last Gift, else null) | chain (T-130, T-132, T-133) |
| `GET /api/wallets/:wallet` | | gains `"gift"`: the unclaimed `Gift` waiting for the wallet's next roll, `{"giver", "id", "colour", "index"}`, or null. `POST /api/characters/roll` then builds the roll with it | chain (T-132) |
| `GET /api/lords/:id/first` | | the `LordFirst` record, `{"lord", "bell", "inputHash", "characters", "ts", "tx"}`, or 404 | chain (T-134) |
| `GET /api/lords` | | C15 M4 | net (T-127) |
| `GET /api/rifts/:id/practice`, `GET /api/ladder/:rift` | | C15 M4 | net (T-129) |
| `POST /api/rooms` | gains `"ladder": true` with `rift` | a free-ladder room (C15 M4) | net (T-129) |

**The verifier.** `resim.gd` refuses (`{"error"}`, exit 1) a `lord_wake` for a lord whose schedule does not wake it in the header's Bell, and checks a `chief` warden roll against its derivation (C13 M4). The output gains the C1 M4 result keys.

**Verdicts.** For a result with `stele` the server derives the copy's opening from its Bell record and the offering (C12 M4) before comparing; a mismatch is `void`, like any opening mismatch.

**The seam** in `server/src/chain/hooks.ts` gains (called by net):

| Function | Called by | Does |
|---|---|---|
| `writeBloodline(asset, op, arg, key)` | the race halls (T-128) | `write_bloodline` (C20); resolves with the signature or rejects with the program's error |
| `liftMark(asset, mark, key)` | the temple (T-128) | `lift_mark` |
| `lastGiftTx(owner, asset, slot)` | the Last Gift desk (T-128) | builds `last_gift`, signed by the authority, for the owner to sign |
| `recordLordFirst(lord, bell, inputHash, characters)` | `settleRun` (T-127) | `record_lord_first` when no record exists; a retry that meets the account reads as done |
| `onRunVerified(run, actions)` | as before | DescentRecord v3 (C11 M4) with `rites`, `marks`, `raw_served` and `rifts_lordstone`, and the `Bloodline` account when `raw_served` is above 0 |

**Code that must change**

- chain: T-130 the bloodline and heart routes, the view's `blood` and `writeBloodline`; T-132 the gift in both views and the roll, and `lastGiftTx`; T-133 the view's `rites` and `marks`, `liftMark` and DescentRecord v3; T-134 `recordLordFirst` and the first-kill route.
- net: T-127 `/api/lords` and `recordLordFirst` from `settleRun`; T-128 the halls' calls; T-129 the ladder and practice routes and the Stele's record check.
- sim: T-120 and T-121 `resim.gd`'s checks.
- client: T-137 the bloodline and heart signing and the gift on the roll screen; T-136 the lords.

## C6. Program instructions (amended 2026-11-27)

Anchor program `noonfall` in `programs/noonfall`. Seeds are byte strings; numbers are little-endian. Account layouts of the characters are in C10.

**Pools**

| Instruction | Signer | What it does |
|---|---|---|
| `initialize(authority)` | deployer | Creates `Config` (PDA `["config"]`) naming the server key that may open pools, post results and write descents |
| `create_pool(pool_id, params)` | authority | Creates `RiftPool` (PDA `["pool", pool_id u64]`): rift id, class, band, party size, entry lamports per member, closing time, rake basis points (at most 2,000), minimum parties, seed commitment. **The class must be 1 (OPEN)** (`InvalidPool`): the byte stays for the layout, there are no other classes |
| `enter_party(party_id)` | a member **and** the authority | Creates `PartyEntry` (PDA `["party", pool, party_id u64]`) and `Membership` (PDA `["member", pool, wallet]`), checks the member's `Character` (below) and stakes the first member's entry |
| `join_party()` | a member **and** the authority | Adds a member to a party that is not yet full, checks the member's `Character` and stakes their entry. `Membership` makes one wallet one party per pool |
| `post_clear(clear)` | authority | Records a full party's verified clear (ticks, deaths, input hash, state hash, attempt number, at most 3 per party, and now the descent id) and keeps the better one. `ticks` is the **clear tick**, the warden's death (C11), not the end of the spoils window. Accepted until `closes_ts + 600` s or the first payout, whichever comes first |
| `pay_out(amount)` | authority | Pays one member after entries close; the program finds the member's slot from the wallet. Each member is paid at most once; the program checks the 1.5× floor, the paid-place count, first prize to the best clear and the equal split within a party. First place must be paid in full before any other prize (`payoutOrder()` in `payout.ts`) |
| `close_pool(results_hash, seed, refund)` | authority | Checks the revealed seed against the commitment and closes the pool. **Fails unless paid + rake = stakes**, and unless `refund` equals the refund the program derives itself (fewer complete parties than the minimum, or no clear posted). Rake is 0 for a refunded pool; stakes of parties that never filled are refunded and sit outside the rake base |

The authority co-signs entries so the server can tie each stake to a room and a verified party. Payout amounts are computed by the server (`server/src/chain/payout.ts`) from the published rule, and anyone can recompute them from the pool's `PartyEntry` accounts.

**The entry check.** `enter_party` and `join_party` take the member's `Character` account (PDA `["character", asset]`) and refuse unless, with `b` = the pool's band:

1. its `owner` is the member (`NotOwner`);
2. it is alive and not in a descent (`InDescent` when locked, `NotAlive` for rolled, dealt or dead);
3. `BAND_ENTRY_LEVEL[b] ≤ level` (`BelowBand`) and `level ≤ BAND_LEVEL_CAP[b]` (`AboveBand`);
4. every filled essence slot has `rated ≥ BAND_BEST_GRADE[b]` (`EssenceAboveBand`). Grade 9 is the weakest, so "at or below the band's best grade" is a rated grade number at or above it. The program reads only `rated`, which the authority wrote (C10); it needs no essence table.

The entry records the character: `PartyEntry` gains `characters: [Pubkey; 5]` (each member's asset, slot order) and `Membership` gains `character: Pubkey`. `PartyEntered` and `PartyJoined` gain `character`.

**Characters**

| Instruction | Signer | Accounts | Arguments | Effect |
|---|---|---|---|---|
| `roll_character()` | owner (pays) | owner, config, wallet record (created if needed), asset, character (created), Core program (feature `core-asset`), system program | none | A new `Character` in state rolled, `commit_slot` = the current slot; the wallet record's `living` = the asset. With `core-asset`, the Core asset is created, frozen to the owner |
| `reveal_character()` | anyone (pays the fee) | payer, character, the SlotHashes sysvar | none | Derives the creation seed and deals race, the 900 bp, the marks and the zone (C10); rolled → dealt |
| `recommit_character()` | authority | authority, config, character, SlotHashes | none | Only for a roll whose reveal window has passed: `commit_slot` = the current slot, `recommits` + 1 |
| `choose_class(class, name, look)` | owner | owner, character; with `core-asset` also config, asset, Core program | `class: u8`, `name: [u8; 24]`, `look: u8` | Dealt → alive. With `core-asset` the asset is renamed to the name |
| `train(spend)` | owner | owner, character | `spend: Vec<TrainPoint { stat: u8, points: u8 }>`, at most 37 entries | Spends unspent training on sub-stats |
| `begin_descent(descent_id)` | authority | authority, config, character; for a pool attempt also the pool and the party | `descent_id: u64` | Alive → in descent, with `descent_id` and `descent_ts` |
| `record_descent(record)` | authority | authority, config, character, wallet record | `record: DescentRecord` (C11) | In descent → alive, or dead |
| `abandon_descent()` | the authority at any time; anyone from `descent_ts + 7,200` s | signer, config, character | none | In descent → alive, nothing else changes |

Checks, in order, with the error each raises:

- **`roll_character`**: the wallet record's `living` is empty (`HasLivingCharacter`). The asset address is the PDA `["asset", owner, characters u32]` of the wallet record's count, and the character the PDA of that asset (Anchor seeds). Emits `CharacterRolled {asset, owner, index, commit_slot}`.
- **`reveal_character`**: state rolled (`NotRolled`); the SlotHashes window reaches `commit_slot + 2` (`RevealTooEarly`) and still holds it (`RevealExpired`), by the rule in C10. Emits `CharacterDealt {asset, race, attuned, warded, zone, hash_slot, creation_seed}`. Ask for 400,000 compute units.
- **`recommit_character`**: authority (`Unauthorized`); state rolled (`NotRolled`); the window has passed (`NotExpired`). Emits `CharacterRecommitted {asset, commit_slot, recommits}`.
- **`choose_class`**: owner (`NotOwner`); state dealt (`NotDealt`); class 1 to `Config.max_class`, the class numbers of `classes.json` (vanguard 1, striker 2, ranger 3, mender 4, caster 5), else `ClassNotAvailable`. `Config.max_class` (u8, appended to `Config`) is set by the authority with `set_max_class(n)` (authority only, 3 ≤ n ≤ `MAX_CLASS` = 5, `Unauthorized` / `InvalidChoice`); milestone 1 initialises it to 3 and milestone 2 raises it to 5 when the simulation's Mender and Caster are complete, with no program upgrade (amended 2026-11-28: CR-003 decided, Nutsa's M1 gate of three classes kept, the full five ready for M2); a name of 1 to 24 bytes of UTF-8 then zero padding, with no control character, and a look of 0 to 3 (`InvalidChoice`). Emits `ClassChosen {asset, class, name, look}`.
- **`train`**: owner (`NotOwner`); alive and not in a descent (`InDescent`, `NotAlive`); each stat index below 37 and each points above 0 (`InvalidStat`); the sum of points × `BP_PER_POINT[stat]` at most `training_unspent` (`NotEnoughTraining`); each new value at most `RACE_CEILING[race][stat]` (`AboveCeiling`). Creation caps do not bind training; the structural caps are effect caps that the simulation applies, so points past them are wasted, not refused. No respec: nothing lowers a stat. Emits `Trained {asset, spend, training_unspent}`.
- **`begin_descent`**: authority (`Unauthorized`); alive and not in a descent (`InDescent`, `NotAlive`). With a pool and party: the party is the pool's, its `characters` holds this asset (`NotPartyCharacter`), and, unless every descent recorded for the character since it entered was a recorded pool descent of this member in this party (`Character.descents` equals the `descents` its `Membership` recorded at entry plus the member's recorded pool descents), the band checks 3 and 4 of the entry check pass again (`BelowBand`, `AboveBand`, `EssenceAboveBand`). `begin_descent` binds the lock to the pool, party, member and descent id; `record_descent` credits the member's recorded pool descents only for a matching lock; an abandoned or retried descent adds nothing to either count (amended 2026-11-28: CR-007 accepted, superseding the attempts-begun part of CR-005). Emits `DescentBegun {asset, descent_id, pool (default when none), level}`. *Choice:* a character that grew only through this pool's own attempts keeps its place (canon section 11); one that has descended anywhere else since entering is checked again, so entering low, levelling elsewhere and playing above the band is refused. `Membership` records `descents` at entry and counts the member's recorded pool descents (appended fields); counting attempts begun was dropped because a void attempt could hide a descent outside the pool (CR-007).
- **`record_descent`**: authority (`Unauthorized`); in a descent (`NotInDescent`) with this `descent_id` (`WrongDescent`). Then, in this order: `xp` += `xp_gained` (`MathOverflow`); the level the program computes from `XP_FOR_LEVEL` equals `record.level` (`LevelMismatch`) and `training_unspent` += 30 × levels gained; each first kill is a monster number 1 to 511 not yet set (`AlreadyKilled`); each essence goes to a slot below the new level that is empty, with an id above 0, grade 1 to 9, rated 1 to its grade, colour 1 to 13 (`InvalidEssence`, `SlotTaken`); `bells_entered` += `bells`; `descents` += 1; `deepest_floor` = the larger of the two; `items` must be empty until item assets ship (`ItemsNotEnabled`). With a death: state dead, `died_slot`, `death_input_hash`, `death_tick`, `death_cause` written, the wallet record's `living` emptied and `deaths` + 1, and `CharacterDied {asset, slot, input_hash, tick, cause, level}` emitted. Without: state alive. `descent_id` = 0. Emits `DescentRecorded {asset, descent_id, input_hash, xp, level, died}`. Everything gained before a death is written with it, so the epitaph shows the final level.
- **`abandon_descent`**: in a descent (`NotInDescent`); the signer is the authority, or the clock is at least `descent_ts + ABANDON_SECONDS` (`TooEarlyToAbandon`). Emits `DescentAbandoned {asset, descent_id, by}`. *Choice:* the authority may abandon at once (a void run, C5); it gives the server no new power, since withholding a record already ends the same way after 7,200 s.

**Constants** (`constants.rs`), bands indexed from band I:

| Constant | Value |
|---|---|
| `CHARACTER_SEED`, `ASSET_SEED`, `WALLET_SEED` | `"character"`, `"asset"`, `"wallet"` |
| `CLASS_OPEN` | 1 (`CLASS_SPEC` is removed) |
| `BAND_ENTRY_LEVEL` | 2, 4, 6, 7, 9 |
| `BAND_LEVEL_CAP` | 3, 5, 6, 8, 10 |
| `BAND_BEST_GRADE` | 7, 5, 4, 3, 1 |
| `XP_FOR_LEVEL` | levels 1 to 10: 0, 3, 9, 22, 50, 90, 150, 240, 370, 550 |
| `MAX_LEVEL`, `ESSENCE_SLOTS` | 10; 11 (the eleventh is the Waking Ember's, later) |
| `TRAINING_BP_PER_LEVEL` | 30 |
| `REVEAL_DELAY_SLOTS` | 2 |
| `ABANDON_SECONDS` | 7,200 |
| `STAT_COUNT`, `BP_PER_POINT`, `RACE_CEILING`, the deal tables | 37 sub-stats in C10 order; per-race ceilings (255 = none) and the deal weights of the Character Creation note. Hand-written in Rust; a `cargo test` reads `game/data/stats.json` and `races.json` and fails if they differ |
| `METADATA_BASE` | the origin of the Core asset's `uri` (`<origin>/api/characters/`); one devnet deploy in the slice |

**Errors**, appended after `UnevenSplit` (6027) so no code moves:

| Code | Error | Code | Error |
|---|---|---|---|
| 6028 | `NotOwner` | 6041 | `TooEarlyToAbandon` |
| 6029 | `HasLivingCharacter` | 6042 | `InvalidStat` |
| 6030 | `NotRolled` | 6043 | `AboveCeiling` |
| 6031 | `RevealTooEarly` | 6044 | `NotEnoughTraining` |
| 6032 | `RevealExpired` | 6045 | `LevelMismatch` |
| 6033 | `NotExpired` | 6046 | `AlreadyKilled` |
| 6034 | `NotDealt` | 6047 | `InvalidEssence` |
| 6035 | `ClassNotAvailable` | 6048 | `SlotTaken` |
| 6036 | `InvalidChoice` | 6049 | `BelowBand` |
| 6037 | `NotAlive` | 6050 | `AboveBand` |
| 6038 | `InDescent` | 6051 | `EssenceAboveBand` |
| 6039 | `NotInDescent` | 6052 | `NotPartyCharacter` |
| 6040 | `WrongDescent` | 6053 | `ItemsNotEnabled` |

*Amended 2026-11-27 (lead), first to match the program as built in T-004 (open differences from the design notes are tracked in T-022), then for the character redesign of the same day.*

**Code that must change**

- chain: `constants.rs` (the table above, no `CLASS_SPEC`), `state.rs` (`Character`, `WalletRecord`, `PartyEntry.characters`, `Membership.character`, the new events), `error.rs` (the errors above), `create_pool.rs` (class 1 only), `enter_party.rs` and `join_party.rs` (the character account and the entry check), `post_clear.rs` (`descent_id`), eight new instruction files, `Cargo.toml` (`mpl-core` behind the `core-asset` feature), and LiteSVM tests: roll and reveal with SlotHashes set through `set_sysvar`, the deal test vector (`docs/vectors/deal.json`), one living character per wallet, soulbound (`test_soulbound`: a transfer fails alive or dead), every training refusal, the entry check at each band edge, the descent life cycle and both abandon paths.
- net: nothing beyond C5.
- client: nothing directly; it reaches the program only through the Wallet autoload (C10).

### C6 amendment of 2026-11-28 (M2): Bell commitments, Character v2 and record_descent v2

| Instruction | Signer | Accounts | Arguments | Effect |
|---|---|---|---|---|
| `commit_bell(bell_id, commitment)` | authority (pays) | authority, config, bell (created), system program | `bell_id: u32`, `commitment: [u8; 32]` | Creates `Bell` (PDA `["bell", bell_id u32 LE]`). Refused once `unix_timestamp ≥ bell_id × 1,800` (`BellStarted`). Emits `BellCommitted {bell_id, commitment}` |
| `reveal_bell(seed)` | anyone (pays the fee) | payer, bell | `seed: [u8; 32]` | Refused before `bell_id × 1,800 + 1,800` (`TooEarlyToReveal`), once revealed (`AlreadyRevealed`), or unless SHA-256(seed) = commitment (`BellSeedMismatch`; amended 2026-11-28, CR-011: the M1 error 6015 is already named `SeedMismatch`). Writes `seed` and `revealed_ts`. Emits `BellRevealed {bell_id, seed}` |
| `migrate_character()` | authority (pays) | authority, config, character, system program | none | Reallocates a 440-byte v1 `Character` to 600 bytes (C10), `version` 2, new fields zero; any state, dead included. `AlreadyMigrated` for a v2 account |

**`Bell`, 94 bytes:** discriminator 8, `version` u8 at 8 (1), `bell_id` u32 at 9, `commitment` [u8; 32] at 13, `seed` [u8; 32] at 45 (zero until revealed), `committed_ts` i64 at 77, `revealed_ts` i64 at 85 (0 until revealed), `bump` u8 at 93. Rent (128 + 94) × 6,960 = 1,545,120 lamports, paid by the authority; 48 Bells a day. Never closed in M2: keeping or reaping them each season is the owner's decision (T-067).

**Changes to the M1 instructions**

- `roll_character` creates a v2 `Character` of 600 bytes.
- Every instruction that reads a `Character` accepts 440 bytes (v1) or 600 (v2). `begin_descent` and `record_descent` need v2 (`NeedsMigration`); the server sends `migrate_character` first, in the same transaction where it fits.
- `record_descent` takes DescentRecord v2 (C11). After the M1 checks, in order: `bell_id` is 0 or above `last_bell` (`StaleBell`), and when above, `bells_entered` + 1 and `last_bell` = `bell_id` (this replaces v1's `bells`); `portals` sets no bit already in `first_portals` (`PortalTwice`); `curses` is 0 or 15 to 30 (`InvalidCurses`) and becomes `curse_stacks`; `rifts` is empty when `bell_id` is 0, each rift is 1 to 31 (`InvalidRift`) and at least `RIFT_REOPEN_BELLS` after its `rift_bells` entry (`RiftTooSoon`), and its entry becomes `bell_id`. `DescentRecorded` gains `bell_id`.
- `choose_class` takes classes 1 to `Config.max_class` (CR-003 as decided); T-065 adds the Mender and Caster tests, and the authority raises `max_class` to 5 with `set_max_class(5)` once T-054's Mender and Caster are on main.

**Constants:** `BELL_SEED` `"bell"`, `BELL_SECONDS` 1,800, `BELL_REVEAL_SECONDS` 1,800 (after the ring), `CHARACTER_V1_SIZE` 440, `CHARACTER_V2_SIZE` 600, `MAX_OPEN_RIFT` 31, `RIFT_REOPEN_BELLS` 4 (a rift entered at Bell b may be entered again from b + 4), `CURSE_PERSIST` 15, `CURSE_LIMIT` 30.

**Errors,** appended after 6053 (each moved up by 3, to 6057 to 6067, by the M3 amendment below, because CR-006 and CR-009 took 6054 to 6056):

| Code | Error | Code | Error |
|---|---|---|---|
| 6054 | `BellStarted` | 6060 | `InvalidCurses` |
| 6055 | `TooEarlyToReveal` | 6061 | `InvalidRift` |
| 6056 | `AlreadyRevealed` | 6062 | `RiftTooSoon` |
| 6057 | `BellSeedMismatch` | 6063 | `NeedsMigration` |
| 6058 | `StaleBell` | 6064 | `AlreadyMigrated` |
| 6059 | `PortalTwice` | | |

**Code that must change**

- chain: T-067 `Bell`, `commit_bell`, `reveal_bell` and LiteSVM tests (refused at the ring, a wrong seed, too early); T-066 Character v2, `migrate_character`, `record_descent` v2 with a test for each refusal, and the migration rehearsed on a copy of devnet state; T-065 classes 4 and 5 tested; T-071 version bytes on every account type; T-070 batching; T-068 schedules pools with the M1 pool instructions unchanged.
- net: the chain queue carries `commitBell`, `revealBell` and the migrations (T-058, with T-066 for the devnet upgrade).

### C6 amendment of 2026-11-28 (M3): items, the temple, the Tithe and heirs

Item instructions need the `core-asset` feature, which the M3 deploy builds with; a build without it still refuses every item (`ItemsNotEnabled`). **Milestone 1's part is CR-009, accepted:** `create_item_collection`, the purse, and `record_descent` minting the Rimeseal Ring to a living holder, or announcing it owed when the purse cannot pay (C16). M3 builds on it. The `mint_owed` instruction the roadmap listed is not built: an owed find is minted by a later `record_descent` of the same wallet (action 6 below), so only `record_descent` mints (G9).

**Items**

| Instruction | Signer | Accounts | Arguments | Effect |
|---|---|---|---|---|
| `create_item_collection()` (M1, CR-009) | authority (pays) | authority, config, items (created, PDA `["items"]`), Core program, system program | none | Core `create_collection_v2` at `["items"]`: update authority `Config`, name `Noonfall items`, `uri` = `ITEM_METADATA_BASE` + `collection.json`. Once |
| `withdraw_purse(lamports)` | owner | owner, purse, system program | `lamports: u64` | Moves lamports from the purse to the owner, signed with the purse's seeds. The purse keeps 0 or at least `PURSE_MIN` (`PurseBelowRent`) |
| `burn_item(why)` | `why` 1 (salvage) or 3 (sold to the Assay House): the owner **and** the authority; `why` 2 (forfeit): the authority | signers, config, asset, purse (the owner's; for a forfeit, the purse the authority names), items, Core program | `why: u8` | Salvage and sale: the signer owns the asset (`NotOwner`) and it is not frozen (`ItemHeld`). Forfeit: the asset is in Guild custody, owned by `Config` (`NotInCustody`). Burns it through the burn delegate and moves its rent to the purse. Emits `ItemBurnt {asset, why}` |
| `release_item()` | authority | authority, config, asset, to (a wallet), items, Core program | none | An asset in Guild custody (`NotInCustody`) is transferred to `to` and thawed. Emits `ItemReleased {asset, to}` |
| `list_item(price, listing_id)` | the owner **and** the authority | owner (pays), authority, config, character (the seller's), asset, listing (created, PDA `["listing", asset]`), items, Core program, system program | `price: u64` (shards), `listing_id: u64` | The owner owns the asset and the character (`NotOwner`), which is alive and not in a descent (`NotAlive`, `InDescent`); the asset is in the collection (`NotAnItem`) and not frozen (`ItemHeld`). Freezes it and writes the `Listing`. Emits `ItemListed {asset, seller, character, price, listing_id}` |
| `settle_sale()` | authority | authority, config, listing, asset, buyer (a wallet), seller (gets the listing's rent), items, Core program | none | Transfers the asset to the buyer through the transfer delegate, thaws it and closes the listing. Emits `ItemSold {asset, seller, buyer, price, listing_id}` |
| `delist()` | the seller, or the authority | signer, config, listing, asset, seller, items, Core program | none | Thaws the asset and closes the listing. The seller needs no server, so a listed asset is never stranded. Emits `ItemDelisted {asset, by}` |

**Characters**

| Instruction | Signer | Accounts | Arguments | Effect |
|---|---|---|---|---|
| `name_heir(heir)` | owner | owner, character | `heir: Pubkey` | Alive and not in a descent (`NotAlive`, `InDescent`). Writes `heir`, all zero when it is the owner's own wallet. Emits `HeirNamed {asset, heir}` |
| `delete_essence(slot)` | authority | authority, config, character | `slot: u8` | Alive and not in a descent; the slot is filled (`SlotEmpty`). Empties it and adds 1 to `deletions`. The slot does not say what kind its essence is, so the authority refuses a floor-lord essence before it signs (C15). Emits `EssenceDeleted {asset, slot, id, deletions}` |
| `cure_curses(stacks)` | authority | authority, config, character | `stacks: u8` | Alive and not in a descent; 1 ≤ stacks ≤ `curse_stacks` (`InvalidCurses`). Takes `stacks` off `curse_stacks`, and sets it to 0 when that leaves it under 15 (C10 M2). Emits `CursesCured {asset, stacks, left}` |
| `record_tithe(year, amount, deferred)` | authority | authority, config, character | `year: u16`, `amount: u32`, `deferred: bool` | Alive, in a descent or not (`NotAlive`); `year` = `tithe_year` + 1 (`TitheOutOfOrder`); `bells_entered` ≥ 12 × year (`TitheNotDue`); a deferral only while the race's `TITHE_DEFERRALS` exceeds `tithe_deferrals` (`NoDeferral`). Writes `tithe_year`, bit 0 of `tithe_flags` = `deferred`, and adds 1 to `tithe_deferrals` for a deferral. `amount` is only emitted. Emits `TitheRecorded {asset, year, amount, deferred}` |
| `condemn_character(cause)` | authority; for a surrender also the owner | authority, [owner], config, character, wallet record | `cause: u8`: 1 the Tithe, 2 surrender | Alive and not in a descent. The Tithe needs `bells_entered` ≥ 12 × (`tithe_year` + 1) + 2, its two grace Bells spent (`TitheNotOverdue`); any other cause is `InvalidCause`. Writes the death as `record_descent` does: state dead, `died_slot` the current slot, `death_input_hash` zero, `death_tick` 0, `death_cause` `CAUSE_TITHE` or `CAUSE_SURRENDER`, the wallet record's `living` emptied and `deaths` + 1. Emits `CharacterDied` with a zero input hash |

**Changes to the M1 and M2 instructions**

- `roll_character` takes two optional accounts, `parent` (a `Character`) and `lineage` (created at `["lineage", parent asset]`, paid by the wallet). With them the parent must be dead (`NotDead`) and its heir must be the rolling wallet, which is its `heir`, or its `owner` when `heir` is zero (`NotHeir`). The lineage account must not exist yet, so each dead character has one child. Writes the `Lineage`; `CharacterRolled` gains `parent` (default when none). Without them the roll is as before.
- `begin_descent` takes, after its accounts, the items collection, the Core program and the character's item assets in its sheet's order (C9): at most `MAX_ITEMS` (`InvalidItem`), each the owner's (`NotOwner`), in the collection (`NotAnItem`) and not frozen (`ItemHeld`). For a pool attempt each equipment asset's `tier` attribute is at most the band, and its relics are at most `BAND_RELICS[b]`, none of a better tier than `BAND_RELIC_BEST[b]` (`ItemAboveBand`, `RelicsAboveBand`); the relic allowance and the gear score are the audit's (C9). Freezes each and writes `carried` and `carried_hash` (C10).
- `record_descent` keeps CR-009's accounts (after membership: owner, purse, items, Core program, system program, then one account per `items` entry, in order; an owed mint is followed by its finder's `Character` when that is not this record's own) and takes M3's `ItemOut` (below). The item steps come after the M1 and M2 steps and before the death:
  1. The entries with action thaw, guild or burn come first and name exactly the carried assets, in `begin_descent`'s order (`CarriedMismatch`).
  2. Finds (mint or owe) and owed mints (action 6) follow: at most `MAX_ITEMS` in all, none in a record with a death (`InvalidItem`). A find's account is the PDA of (this character, `descents` after this record, its place in `items`), as in CR-009; every `ItemRef` and name is valid (`InvalidItem`). An owed mint's account is the PDA of its finder's descent and place; that descent is recorded (`NotRecorded`), its finder belongs to this record's owner (`NotOwner`), and the account is empty (`AlreadyMinted`).
  3. Each entry then acts. A mint (action 1 or 6) is paid from the purse when the purse holds the rent of `ITEM_ASSET_MAX_BYTES`, plus `CORE_FEE` and `PURSE_MIN`. Otherwise the find is announced as owed (`ItemOwed`, as CR-009) and an owed mint simply stays owed. An owe (action 2) emits `ItemOwed`. A thaw unfreezes. A guild transfers the asset to `Config` and keeps it frozen. A burn returns the rent to the purse.
  4. `carried` = 0 and `carried_hash` zero.
- `abandon_descent` takes the collection, the Core program and the carried assets in the same order (`CarriedMismatch`) and thaws each, so the anyone-after-7,200-seconds path frees them too.
- Every M3 instruction that reads a `Character` needs v2 (`NeedsMigration`).

**Types**

```rust
pub struct ItemRef { pub kind: u8, pub number: u16, pub pattern: u8, pub tier: u8 }   // C16
pub struct ItemOut {
    pub action: u8,      // 1 mint a find, 2 owe a find, 3 thaw, 4 guild, 5 burn, 6 mint an owed find
    pub item: ItemRef,   // 1, 2, 6: what it is; zero otherwise
    pub descents: u16,   // 6: the finder's descent that owed it; 0 otherwise
    pub place: u8,       // 6: its place in that record; 0 otherwise
    pub name: String,    // 1, 6: the asset's name, 1 to 32 bytes of UTF-8 with no control character; empty otherwise
}
```

This `ItemOut` replaces M1's `{id, asset}` (CR-009) at the M3 upgrade, and the server's record builder changes with it. M1's `MINTABLE_ITEMS` table gives way to the per-kind range checks of C16 and the name passed by the authority, so new content never needs a program upgrade. `ItemMinted` and `ItemOwed` keep CR-009's fields and gain `kind`, `pattern` and `tier`.

**`Listing`, 130 bytes:** discriminator 8, `version` u8 at 8 (1), `asset` Pubkey at 9, `seller` (the wallet) at 41, `character` at 73, `price` u64 at 105 (shards; for display), `listing_id` u64 at 113, `listed_ts` i64 at 121, `bump` u8 at 129. Rent (128 + 130) × 6,960 = 1,795,680 lamports, paid by the seller and returned at the close.

**`Lineage`, 74 bytes:** discriminator 8, `version` u8 at 8 (1), `parent` Pubkey at 9, `child` Pubkey at 41, `bump` u8 at 73. Rent 1,405,920 lamports, paid by the rolling wallet; never closed.

**Constants:** `ITEM_SEED` `"item"`, `ITEMS_SEED` `"items"` (the collection), `PURSE_SEED` `"purse"`, `LISTING_SEED` `"listing"`, `LINEAGE_SEED` `"lineage"`; `MAX_ITEMS` 8; `ITEM_ASSET_MAX_BYTES` 640 and `CORE_FEE` 1,500,000 (CR-009); `PURSE_MIN` 890,880 (the rent of an empty account), so a mint needs 7,736,160 lamports in the purse at today's rent; `ROYALTY_BP` 500; `ITEM_METADATA_BASE` (set at build time from `NOONFALL_ITEM_METADATA_BASE`, CR-009); `TITHE_BELLS` 12; `TITHE_GRACE_BELLS` 2; `TITHE_DEFERRALS` by race number 0, 0, 0, 2, 3, 0; `CAUSE_TITHE` 65,281; `CAUSE_SURRENDER` 65,282; `BAND_RELICS` 1, 2, 2, 3, 3; `BAND_RELIC_BEST` 4, 4, 3, 2, 1 (relic tiers by digits).

**Error numbers, reconciled.** The program as built for M1 holds 6054 `PoolIdUsed` and 6055 `WrongTreasury` (CR-006, accepted) and 6056 `InvalidItem` (CR-009), so the M2 errors written above as 6054 to 6064 take **6057 to 6067**, in the same order (`BellStarted` 6057 to `AlreadyMigrated` 6067). None of them is deployed yet (T-066, T-067). `ItemsNotEnabled` (6053) stays only in a build without `core-asset`. M3's errors follow:

| Code | Error | Code | Error |
|---|---|---|---|
| 6068 | `NotAnItem` | 6077 | `SlotEmpty` |
| 6069 | `ItemHeld` | 6078 | `TitheOutOfOrder` |
| 6070 | `CarriedMismatch` | 6079 | `TitheNotDue` |
| 6071 | `AlreadyMinted` | 6080 | `NoDeferral` |
| 6072 | `NotRecorded` | 6081 | `TitheNotOverdue` |
| 6073 | `PurseBelowRent` | 6082 | `NotDead` |
| 6074 | `NotInCustody` | 6083 | `NotHeir` |
| 6075 | `ItemAboveBand` | 6084 | `InvalidCause` |
| 6076 | `RelicsAboveBand` | | |

`InvalidItem` (6056) covers every malformed item list: more than eight, a bad `ItemRef` or name, an account out of order or at the wrong address.

**Guards.** G9 is a check on `programs/`: nothing but `record_descent` calls Core's create for an item, and nothing creates a fungible mint. G5 holds: `condemn_character` is the only new writer of a death, and nothing writes a dead character (an owed mint only reads its finder).

**Code that must change**

- chain: T-095 the M1 base of CR-009 carried into M3 (`ItemRef`, names passed in, the owe and owed-mint actions, the purse and `withdraw_purse`) and the G9 check; T-096 the carried assets in `begin_descent`, `record_descent` (thaw, guild, burn) and `abandon_descent`, the pool check, `release_item` and `burn_item`; T-097 `Listing`, `list_item`, `settle_sale` and `delist`; T-098 `delete_essence`, `cure_curses`, `record_tithe` and `condemn_character`, with G5's test extended; T-099 `name_heir`, `Lineage` and the roll's parent; T-101 the compute of a record with eight carried assets and eight mints, with owed finds carried into the next record where one transaction cannot hold it; T-066 and T-067 the M2 errors at their new numbers; LiteSVM tests for every refusal above.
- net: the chain queue carries the new hooks (T-090 to T-094, each as it needs them).

### C6 amendment of 2026-11-28 (M4): bloodlines, gifts, rites, marks, lords and record_descent v3

**New instructions** (C20 gives the bloodline and gift instructions' accounts, checks and effects in full)

| Instruction | Signer | Arguments | Effect |
|---|---|---|---|
| `open_bloodline()` | owner (pays) | none | Creates the character's `Bloodline` (C20) |
| `set_heart(set)` | owner | `set: u8`: 1 Body, 2 Mind, 3 Spirit | Writes a Dragonkin's heart set (C20) |
| `write_bloodline(op, arg)` | authority | `op: u8`, `arg: u8` | A paid race-hall step: a mark stage, the pact rite, a feeding, a Word (C20) |
| `last_gift(slot)` | the owner **and** the authority | `slot: u8` | A Barbarian's death by choice, leaving a `Gift` for the wallet's next character (C20) |
| `lift_mark(mark)` | authority | `mark: u8`, a `marks.json` number | Alive and not in a descent (`NotAlive`, `InDescent`); the mark's bit is set (`NoMark`). Clears it. Emits `MarkLifted {asset, mark}` |
| `record_lord_first(lord, bell_id, input_hash, characters)` | authority (pays) | `lord: u8` (1 to 255), `bell_id: u32`, `input_hash: [u8; 32]`, `characters: Vec<Pubkey>` (1 to 5) | Creates `LordFirst` at `["lord", lord u8]`: refused when it exists (`LordAlreadyFirst`), or for `lord` 0 or a list of 0 or more than 5 (`InvalidLord`). Emits `LordFirstKill {lord, bell_id, input_hash, characters}` |

**`LordFirst`, 216 bytes:** discriminator 8, `version` u8 at 8 (1), `lord` u8 at 9, `bell_id` u32 at 10, `input_hash` [u8; 32] at 14, `count` u8 at 46, `characters` [Pubkey; 5] at 47 (unused entries zero), `ts` i64 at 207, `bump` u8 at 215. Rent 2,394,240 lamports, paid by the authority; at most one per lord, never closed.

**Changes to the M1 to M3 instructions**

- `reveal_character` deals by the deal v2 (C10 M4) when `hash_slot` ≥ `DEAL_V2_SLOT`. `CharacterDealt` gains `clan: u8` and `called: bool` (0 and false for the other races and for v1 deals).
- `roll_character` takes, after `parent` and `lineage`, an optional `gift` (C20).
- `record_descent` takes DescentRecord v3 (C11 M4) and, after the item accounts, the character's `Bloodline` when `raw_served` is above 0 (`BloodlineMissing` without it). After the M3 steps and before the death, in order:
  1. An essence into a filled slot is accepted only as an upgrade: the same `id`, the slot's colour not 13, the new colour 13. It replaces `grade`, `rated` and `colour` (`SlotTaken` otherwise). An essence whose `id` ≥ `LORD_ESSENCE_MIN` is refused when the character already holds one (`LordEssenceHeld`).
  2. `rites` sets no bit already in `Character.rites` (`RiteTwice`) and is OR-ed in; `marks` is OR-ed into `Character.marks`, so a held mark stays one mark.
  3. `raw_served` is taken off `Bloodline.raw_ticks`, never below 0.
  4. For each `rifts[i]` whose bit is set in `rifts_lordstone`, `RiftTooSoon` is not checked and `rift_bells` is left unchanged.
- `delete_essence` refuses a slot whose `id` ≥ `LORD_ESSENCE_MIN` (`LordEssence`): the program now enforces what M3 left to the authority's signature.
- `begin_descent`'s pool check refuses any regalia (kind 5) or lordstone (kind 6) asset (`ItemAboveBand`, C16 M4).

**Constants:** `BLOODLINE_SEED` `"bloodline"`, `GIFT_SEED` `"gift"`, `LORD_SEED` `"lord"`; `BLOODLINE_SIZE` 128, `GIFT_SIZE` 115, `LORD_FIRST_SIZE` 216; `DEAL_V2_SLOT` (u64, set at build time from `NOONFALL_DEAL_V2_SLOT`; 0 on a new cluster); `LORD_ESSENCE_MIN` 1,000; `CAUSE_LAST_GIFT` 65,283 (kept by C10 M3); `MARK_STAGES` 6, `BRANCH_STAGE` 3, `RAW_MARK_TICKS` 18,000, 27,000, 36,000, 54,000, 72,000, 108,000 (stages 1 to 6); `PACT_LEVEL` 2, `BEAST_STAGES` 5, `BEAST_STAGE_BELLS` 3; `WORD_LEVELS` 3, 5, 7, 9; `GIFT_LEVEL` 4; `CLAN_PACKETS` VIS +4, BON +2, SIX +4, END +4 (clans 1 to 4); `CALLED_BELOW` 40, `CALLED_CHIPS` 4, `HEART_CHIPS` 9. As for the deal tables, a `cargo test` reads `races.json` and fails if they differ.

**Errors,** appended after `InvalidCause` (6084). If the program as built holds errors past 6084 when T-130 starts, these move up in the same order and this table is renumbered, as M3 did for M2's.

| Code | Error | Code | Error |
|---|---|---|---|
| 6085 | `WrongRace` | 6095 | `NoMark` |
| 6086 | `StageMax` | 6096 | `TitheUnpaid` |
| 6087 | `RawMark` | 6097 | `LordEssence` |
| 6088 | `NotCalled` | 6098 | `LordEssenceHeld` |
| 6089 | `PactTaken` | 6099 | `RiteTwice` |
| 6090 | `NoPact` | 6100 | `BloodlineMissing` |
| 6091 | `TooSoonToGrow` | 6101 | `NotGiftee` |
| 6092 | `LevelTooLow` | 6102 | `GiftClaimed` |
| 6093 | `WordKnown` | 6103 | `LordAlreadyFirst` |
| 6094 | `NoHeart` | 6104 | `InvalidLord` |

**Guards.** G9 holds: regalia and lordstones are minted only by `record_descent`. G5: `condemn_character` and `last_gift` are the two writers of a death without a run, and nothing writes a dead character.

**Code that must change**

- chain: T-130 `open_bloodline`, `set_heart`, `write_bloodline`, `Bloodline` and `raw_served`; T-131 the deal v2 in `reveal_character`, `DEAL_V2_SLOT` and `CharacterDealt`; T-132 `last_gift`, `Gift`, the roll's `gift` and G5's test; T-133 DescentRecord v3, the upgrade in place, `rites`, `marks`, `lift_mark`, and `LORD_ESSENCE_MIN` in `record_descent` and `delete_essence`; T-134 kinds 5 and 6, the pool refusal, `record_lord_first` and `LordFirst`; LiteSVM tests for every refusal above.
- net: the chain queue carries `writeBloodline`, `liftMark` and `recordLordFirst` (T-127, T-128).

## C7. Content data (amended 2026-11-27)

`game/data/*.json`, read by the simulation through `game/sim/content.gd` and by the server through `server/src/net/content.ts`. Integers and strings only; no floats. Ids are lowercase snake case and never change once shipped. **A `number` never changes and is never reused either**: the program stores numbers, not ids (C10).

| File | Holds |
|---|---|
| `baselines.json` | Replaces `kits.json`. The Baseline sheets, for tests and reference pilots only, keyed `<class>_b<band>` (`vanguard_b1`, `striker_b1`, `ranger_b1`). Each is a C9 sheet whose `asset` is its key. The band I sheets are the three former kit stat blocks (Baseline HP 183, 168 and 159; mean 170). Never offered to a player, never in a lobby |
| `classes.json` | New. Classes keyed by id: `number` (C10), `name`, `slice` (0 or 1), `families` (weapon family ids), `weapon` (the tier-1 class weapon, an `items.json` id), `passive` (`id` and its integers), `active` (`id`, `resource` `"stamina"` or `"soul"`, `cost`, `cooldown` in ticks, and its integers), `start` (the bound kit, `[{"id", "count"}]`, weapon first) |
| `races.json` | New. Races keyed by id: `number` (C10), `name`, `weight` (roll weight, the six sum to 100), `groups` (`body`, `mind`, `spirit` draw weights), `favoured` (two stat codes), `floors` and `ceilings` (`{code: points}`; a code with no ceiling is absent), `looks` (4) |
| `stats.json` | New. The 37 sub-stats in C10 index order: `code`, `group`, `bp` per point, `cap` (the creation cap) |
| `items.json` | New. Items keyed by id: `number` (the on-chain id of an item asset), `name`, `kind` (`weapon`, `armour`, `consumable`, `tool`, `relic`, `riftkey`, `phial`), `tier`, `asset` (1 when it mints, C10), and the integers of its kind (a weapon: `family`, `type`, `base`, `windup`, `recovery`, `range`, `arc`, `guard`) |
| `monsters.json` | Monsters: id, `number` (now on chain: the first-kill bit and the death cause), name, grade, family, behaviour, hp, speed, attacks |
| `essences.json` | Essences: id, `number` (on chain, C10), `grade` (printed), `kind` (`normal`, `warden` or `lord`), `colours` (colour ids, C10), stat line, passive, actives keyed by colour |
| `rifts.json` | Rifts: numeric id (`number`, the `.nfl` rift id), string id, name, `kind` (`training`, `floor` or `sealed`), `floor` (1 to 10, 0 for training), `band`, arena, rooms, spawns, boss, `time_limit` |

Rift ids: 0 = `training` (the foundation's test arena), 1 = `rimehollow`, 2 = `lantern_caves`. Stat codes are upper case; the element sub-stats are `SEN_FIRE` to `SEN_DARK` and `RES_FIRE` to `RES_DARK`. Element, colour and zone ids are the C10 enumerations.

**Code that must change**

- sim: `kits.json` becomes `baselines.json` in C9 form; `classes.json`, `races.json`, `stats.json` and `items.json` are written; `essences.json`, `monsters.json` and `rifts.json` gain the fields above (the Lantern Caves as rift 2); `content.gd` gains `baseline()`, `class_def()`, `race()`, `item()`, `stat_order()` and loses `kit()`.
- net: `content.ts` drops `kits()` and `defaultKit()` and reads `rifts.json` `kind` and `time_limit`.
- chain: reads `races.json`, `stats.json`, `essences.json` (rated grade) and `monsters.json` (numbers) to build sheets and descent records.

### C7 amendment of 2026-11-28 (M2)

**New files**

| File | Holds |
|---|---|
| `floors.json` | Floors keyed by id (floor 1 is `lantern_caves`): `number` (1 to 10; the Undercroft is 11), `name`, `band`, `close_tick` (C12), `rebuilt` (1 for floors 1 to 5 and the Undercroft), `rift_chance` (in 100; floor 1 is 60), `next` (the floor its portal leads to, 0 for none), `portal_open` (0 in M2: placed and shut). The generator's own fields (zones with their ids, cells, room counts, families and light; the centre and the outer edge; the rift anchors in the order the opening's step 4 counts them; pack budgets; roaming packs) are read only by the sim (T-049) |
| `traps.json` | Traps keyed by id: `number` (a death cause is 32,768 + n, C10), `name`, `damage` (fixed damage by band, five values), `telegraph` (ticks; at least 15, and 24 for damage of half the band's Baseline HP or more), `curse` (stacks added, 0 for none), and the sim's own trigger, detection and disarm fields (T-051) |
| `fields.json` | Field effects keyed by id, the frame of Hazards: the Rimehollow's hypothermia moves here from `rifts.json`, with heat, blight and gloom for later floors. `number` (a death cause is 49,152 + n), `name`, `gain`, `loss`, `max` and `stages` (each its threshold and effects); read only by the sim (T-051) |
| `families.json` | Monster families keyed by id: `name` and `affinity` (`{damage type: percent}`, 150 weak, 50 resistant, 0 immune); read only by the sim (T-050) |
| `traits.json` | Monster traits keyed by id (`ethereal`, `rime`, `shade`, `undead_core`, ...) with their integers; read only by the sim (T-050) |
| `statuses.json` | On main since T-110 (this row answers sim's message of 2026-11-27 23:55). Statuses for delvers and monsters keyed by id: `number`, `base` (ticks), `slow`, `element`, `resist` (`stat`, `div`, `cap`), `stack` (`refresh`, `stacks`, `none`), `pulse`, `hard`, `stops` and the rest of the Status Effects table; the curse constants join it under `curse` (T-051). Read only by the sim |
| `bands.json` | On main. Bands keyed by number: `floors`, `entry_level`, `level_cap`, `best_grade`, `warden`, `heavy`, `baseline_hp`, `rift`, `race_mechanic_cap`. Read by the sim; the program's band constants (C6) must equal it |

**New fields**

| File | Gains |
|---|---|
| `monsters.json` | `archetype` (`skirmisher`, `shooter`, `brute`, `ambusher`; `summoner`, `caster`, `flier`, `tower` and `swarm` as their first users arrive), `traits` (ids), `affinity` (overrides of the family's), `attacks` (the data-driven attack list of the family notes) (T-050) |
| `essences.json` | `skill` on the passive and on every active: a skill id, which No Duplicates compares (T-053); `mechanic` (a tag); and an optional `rated`, which overrides the kind's rule for the rated grade (C10) |
| `classes.json` | `playable` (1 for all five once T-054 lands; `slice` stays as written); the Caster's `attuned` and `spark` as in the Classes note. Passives and actives dispatch on `kind`, as T-109 made them (sim's message of 2026-11-27 22:55) |
| `items.json` | `focus` per the choice below |
| `rifts.json` | `kind` gains `open` (a rift entered only by its quake, never by a room or a pool); `weight` (0 to 10) on every rift that opens on its `floor` by quake, the Rimehollow 10 while its `kind` stays `sealed` for its pools; such a rift's `number` is 1 to 31 (C10); `room_budget`, `enrage` and `collapse` (`{"first": 10, "step": 10, "every": 30}`) (T-052) |
| `baselines.json` | `mender_b1` and `caster_b1`, keeping the five-class mean Baseline HP at 170 (T-054) |

Rift 2 (`lantern_caves`, the slice's North Warrens alone) stays for practice and tests; the whole floor is `floors.json` floor 1.

*Choice:* the Caster's weapon is the **focus**, the sixth family, one-handed: tier-1 base 10, `type` 3 (magic in the attuned element, through element sensitivity and MR), a light bolt of 96 px at 6 px a tick with the bow's timings (wind-up 8, active 1, recovery 14; heavy 16, 1, 28, double damage), weight 500 g. Spark, at 120 px, out-reaches it. The **staff** is a different family, the mages' (Non-essence Powers, M6). Classes and Equipment Tiers now say so.

*Choice:* the Vampire's essence rates its printed grade 5, band II, as its own note, Duke Veyran, the Sanguine Bastion and the Bulwark build say; the warden rule of two grades better does not apply to it. Its `essences.json` entry carries `rated` 5, and the Warden and Floor-Lord Essences table now reads band II.

**Code that must change**

- sim: T-049 `floors.json`; T-050 the monster fields, `families.json` and `traits.json`; T-051 `traps.json`, `fields.json` and the curse constants; T-052 the rift fields; T-053 `skill` and `mechanic`; T-054 `playable`, the focus and the two Baselines; T-056 the Margin Rule on all five band I Baselines.
- net: `content.ts` reads `floors.json` (`close_tick`, `rift_chance`, `next`) and the rifts' `number`, `floor` and `weight`, for the relay's end tick (T-057) and the Bell record (T-058).
- chain: the hook reads `rated` before the kind's rule and the trap and field numbers for death causes (T-066).
- client: floor names and close ticks (T-072, T-073), trap ids for the tells (T-073), monster ids and families for the renderer (T-074), the five playable classes (T-075).

### C7 amendment of 2026-11-28 (M3): patterns, tiers, prices, relics and grades

**New files**

| File | Holds |
|---|---|
| `relics.json` | Reckoned relics keyed by id; `rimeseal_ring` moves here from `items.json` and keeps №9311. `number` (the catalogue №, 1 to 9,999; on chain a relic is kind 2 with this number, C16), `name`, `tier` (by digits: 4, 3, 2 or 1), `slot` (`head`, `hands`, `feet` or `trinket`), `assay` (20,000 for four digits, 250,000 for three, 2,500,000 for two, 0 for one: never bought), `audit` (`{"offence", "survival"}`, bp-eq), `life` (minutes) or `uses`, `cooldown`, `drawback`, `primary` (the key of its primary number), `reprieve` (0 or 1), `secret` (0 or 1), and its effect's integers (T-085) |
| `grades.json` | Monster grades keyed `"1"` to `"9"`: `shard` (the noonshard's value: 500,000, 150,000, 50,000, 15,000, 5,000, 1,500, 400, 100, 20), `shard_weight` (g: 800, 600, 500, 400, 300, 200, 100, 50, 20) and `posted` (the Guild's posted orb price: 8,000,000, 3,000,000, 1,200,000, 500,000, 200,000, 60,000, 15,000, 4,000, 1,000; a warden essence posts at 3 times its grade's). Read by the sim (the haul, the loot vote) and by the server (assay values) |

**New fields**

| File | Gains |
|---|---|
| `items.json` | On every entry `price` (the list price in shards; 0 = the city never sells it), `weight` (g), `carry` (the carry limit; 0 = weight only), `limit` (a shared limit's name: the six draughts share `"draught"`, 6) and `sold` (`"stall"`, `"smithy"`, or absent). New kinds: `material` (one entry per grade, with `grade`; its list price is twice the grade's shard), `scroll`, `phial` (the empty phial, a good at 150,000) and `riftkey` (one entry; the rift is the piece's own field, C9). The consumables of Consumables and Tools with their effect integers (T-080). Equipment: the six weapon entries, and new entries `offhand`, `body`, `head`, `hands`, `feet` and `trinket`, each with `slot`, `units` (weapon 2, offhand 2, body 3, the others 1) and `patterns` (`{"mail": {"number": 2, "line": {"BON": 1, "END": 1}, "weight": 6000}}`, the line giving each sub-stat's points per tier t; the weapons share `edge`, `brute` and `balance`) (T-084). A piece is (`id`, `pattern`, `tier`), and its list price is `units` × its tier's `unit_price` (`bands.json`). A class weapon with no pattern is the bound kit's plain piece |
| `bands.json` | `gear`, for tier b = band b: `base` 10, 12, 14, 16, 18; `unit_price` 120, 600, 9,000, 90,000, 900,000; `durability` 300, 400, 540, 720, 960 (points of 1,800 ticks); `material` grade 9, 8, 6, 4, 2. `relics`: `worn` 1, 2, 2, 3, 3; `allowance` 40, 80, 120, 160, 200; `best` 4, 4, 3, 2, 1. `offence_share` 20, 40, 60, 80, 100 (T-084, T-085) |
| `rifts.json` | `relics`, the rift's relic list `[{"relic": id, "weight"}]` in list order (T-085). On a sealed rift, `issue`: the consumables every member of a pool attempt carries, `[{"id", "count"}]`, with nothing from its own pack (Consumables and Tools rule 11) |
| `floors.json` | Floor 2, `false_sky` (number 2, band 1, `close_tick` 28,800, `rebuilt` 1, `next` 0); Floor 1's `next` 2 and `portal_open` 1; `dark` (1: unlit but for its own sources) (T-081) |
| `classes.json` | `start` keeps its form and is now issued once (C15): the weapon and the clothes are bound and worn unless replaced, and the torch and rations go into the pack at the class choice, to be spent |
| `monsters.json`, `essences.json` | Floor 2's roster, with the archetypes `summoner` and `caster` and `minions` (`{"kind", "count", "cap", "ticks"}`), and the four Floor-2 essences (T-082, T-083) |

Ids are unique across `items.json` and `relics.json`, so a sheet item's `id` names one entry in either.

*Choice (the posted essence prices):* the Guild's posted orb prices are the fixed table in `grades.json`. Loot Rules' weekly mean of the last 20 phial sales is dropped: the loot vote runs inside the simulation, so the price it reads must be content pinned by `SIM_VERSION`, and a price that followed the market would change results with no version bump.

*Choice:* a relic's on-chain number is its catalogue № under kind 2, apart from the `items.json` numbers (kind 1), so №1 to №9 never collide with `axe_shield` (1) to `ration` (9).

**Code that must change**

- sim: T-080 the consumables' fields; T-081 `floors.json`; T-082 and T-083 the Floor-2 roster and essences; T-084 the equipment entries and patterns, and `bands.json` `gear`; T-085 `relics.json` (moving `rimeseal_ring`), `grades.json` (taking T-055's shard values if they sit elsewhere), the rifts' `relics` and `issue`, and `bands.json` `relics`; T-087 the phial entry.
- net: T-089 `price`, `carry`, `limit`, `sold`, `grades.json` and the tier prices for the stalls and the Assay House; T-093 `durability`, `units` and `relics.json` for repairs and salvage.
- chain: T-095 the kinds and number ranges of `ItemRef`; T-096 the band tables for the pool check; T-100 the names in the metadata.
- client: T-103 prices and carry limits; T-104 slots, patterns and lines.

### C7 amendment of 2026-11-28 (M4): the rift sheet, lords.json, rites, marks and devices

**The rift sheet.** Every `rifts.json` rift other than training and `lantern_caves` is one sheet with these keys; the Rimehollow's entry already holds most of them. A new rift adds a sheet and no rule, and `Content` refuses a sheet that breaks a limit (Rift Rules).

| Key | Meaning | Limit |
|---|---|---|
| `number`, `name`, `kind`, `floor`, `band` | As before. `kind` `sealed` for a rift that opens by quake and hosts pools, `open` for one that only opens by quake | `band` is its floor's, except a sealed form that names an over-band variant |
| `weight` | Its weight in its floor's quake draw | 0 to 10 |
| `offering` | 1 when a Stele offering may open it (C12 M4) | |
| `map` | Rooms, doors with their `opens` conditions, device places, spawn points, packs and the warden's place, in the Rimehollow's form | 3 to 5 rooms of 4 to 40 tiles a side, then an arena 24 to 32 tiles wide and 18 to 24 deep |
| `fields` | The field effect: an array of one `fields.json` id | exactly one |
| `devices` | `{kind: {integers}}` for each kind the map places, every kind a `devices.json` id | 0 to 3 kinds |
| `rule`, `rule_args` | The special rule's id in the sim's rule library, and its integers | exactly one |
| `monsters` | The room monsters' ids | 2 or 3 types from at most 2 families; their solo health in total at most 25% of the warden's |
| `warden`, `tell` | `{"kind", "x", "y"}`, and the portal rim's colour id | one warden: grade 8 in band I, 6 or 5 in II, 4 in III, 3 in IV, 2 or 1 in V |
| `variant` | `{"kind", "chance", "tell", "band"}` or absent: drawn when the rift opens, `chance` in 100, never in a sealed rift. A variant above the rift's band shows its `tell` before entry | `chance` 10 |
| `rites`, `marks` | The `rites.json` and `marks.json` ids the rift can give | rites: one per delver per visit, none in a sealed rift |
| `room_budget`, `enrage`, `collapse`, `seal`, `time_limit` | As M2 | band defaults unless stated |
| `relics`, `issue` | As M3 | |
| `lesson` | One sentence: what the rift teaches, for the Codex and the client | |

*Choice:* `fields` stays an array (of one) so the Rimehollow's entry keeps its key; its `braziers` block moves into `devices.brazier` (T-113).

**Rift numbers,** fixed now so every lane agrees: 3 `sanguine_bastion` (sealed, weight 0, offering 1, band I), 4 `verdigris_shaft` (sealed, weight 10, offering 1, band I), 5 `iron_barrow` (sealed, weight 10, offering 1, band I) and 6 `sanguine_bastion_veyran` (sealed, weight 0, offering 0, band II: Duke Veyran's sealed form, named by a band II pool and never opened on a Bell). The Rimehollow (1) gains `offering` 1 and its variant Grusk. A Bell's open rifts stay numbers 1 to 31 (C10 M2).

*Choice:* a sealed form that names its variant warden is its own sheet, with its own number and band. Pools and the program name rifts, not wardens, so the Duke's band II pool needs no new field anywhere.

**New files**

| File | Holds |
|---|---|
| `devices.json` | Device kinds keyed by id, Rift Rules' shared library: `brazier` (moved from `rifts.json`), `font`, `lamp_rack`, `oil_keg`, `cracked_wall`, `lodestone`, `basin`, `anvil`, `war_drum`, `lantern` and `anchor`, each with its integers (channel ticks, radius, uses, health). Read by the sim; the client draws them by id |
| `lords.json` | Floor lords keyed by id: `number` (1 to 255: the `lord_wake` stamp's lord, the regalia's `ItemRef` number and `LordFirst`'s seed), `monster` (its `monsters.json` id: the first-kill bit and the death cause), `name`, `floor`, `grade`, `interval` and `phase` (awake in Bell b when b mod `interval` = `phase`), `writ` (the default price: 2 × its grade's shard, 3,000 for Morrowgrim and 10,000 for Old Hollowmaw), `enrage` (12,600 for both), `leash` (300), `tolls` (`{pattern id: percent}` and `cap` 40), `essence` (its floor-lord essence's id), `regalia` (`{"id", "name", "slot", "effects", "audit", "life"}`), and the sim's own fight fields (T-121, T-122). Read by the sim, net (the schedule, the writ's default price, the stamps), chain (numbers) and client. M4: `morrowgrim` 1 (interval 12), `old_hollowmaw` 2 (interval 50) |
| `rites.json` | Rites keyed by id: `number` (1 to 8: bit n − 1 of `Character.rites`), `name`, `stats` (the packet, for example `{"MR": 3}`), `bp`, `where` (a rift or floor id). A character's rites total at most 180 bp (Hidden Pieces), which the sim checks (ERR_RITES). M4: `quicksilver_draught` 1 (MR +3, 90 bp) and `anvil_rite` 2 (PR +3, 90 bp); M5 adds the other rites of Hidden Pieces up to number 8 |
| `marks.json` | Lasting marks keyed by id: `number` (1 to 8: bit n − 1 of `Character.marks`), `name`, `stats` (the packet), `lift` (the temple's price, 2,000). M4: `forsworn` 1 (STR −3, BON −3) |

**New fields**

| File | Gains |
|---|---|
| `races.json` | Each race's mechanic as data (T-123 to T-125): the Barbarian's `marks` (per stage its packet, `raw` ticks and band) and `branches` (each step's packet and the passive); the Beastfolk's `clans` (per clan `number` 1 to 4, `packet`, `sense`) and `pact` (`called_below` 40, `chips` 4, the type bounds 0 to 33, 34 to 66, 67 to 99, the stage table); the Dragonkin's `heart` (`chips` 9 and the three sets' packets) and `words` (per Word `number` 1 to 4 and its skill, `levels` 3, 5, 7, 9); and the race actives' skill ids, which join the skill pages after the essence actives. The program's constants (C6 M4) must equal it |
| `bands.json` | `blood`: the dormancy caps of a pool attempt per band, `marks` 2, 3, 4, 5, 6; `beast` 1, 2, 3, 4, 5; `words` 1, 2, 2, 3, 4 (beside `race_mechanic_cap` 40 to 200) |
| `monsters.json` | `stele` on the grade-8 kinds whose noonshard favours a rift: `sabre_cat` and `werewolf` → `rimehollow`, `gravefiend` → `sanguine_bastion`, `cairn_golem` → `verdigris_shaft`, `shale_wyrm` → `iron_barrow`. The M4 monsters: Hollow Mail, Charnel Golem, Ossuary Knight, Ridge Stalker, Ramhorn and the Rimefox; Ser Halrec, the Foreman, Ferrun, Grusk, Duke Veyran and his Thralls; the Orc Warchief and the Orc Overlord; Morrowgrim and Old Hollowmaw |
| `essences.json` | The M4 essences. **Floor-lord essences take numbers from 1,000** (the Dread Essence 1,000, the Abyss Essence 1,001); every other essence stays below 1,000, so the program tells a lord's essence by its number (C6 M4). An essence a warden drops in its warden form gains `warden` (`{"line": {...}}`, the line × 3 ÷ 2 with Endurance making up the net, Warden and Floor-Lord Essences); its orb is rainbow, the sheet's colour `rainbow` selects that line and every active, it keeps the essence's number, and the chain rates it two grades better than printed, never better than 1 |
| `items.json` | Kind `offering`: `offering_rimehollow`, `offering_sanguine_bastion`, `offering_verdigris_shaft`, `offering_iron_barrow`, each with `rift`, `grade` 8, `weight` 50, `price` 0 (never sold by the city); its assay is its grade's shard, 100. Kind `lordstone`: `lordstone_1` with `floor` 1 and `asset` 1. A regalia's id is its `lords.json` entry's and is unique across `items.json`, `relics.json` and `lords.json` |
| `floors.json` | Floor 1: `stele` (the Stele's place in its chamber, which T-049 placed) and `lords` (the lords whose places the generator makes: Old Hollowmaw's shelf, drawn from `child(floor seed, "lord:old_hollowmaw")`). Floor 2: `camp` (the war camp's yard and tent, its three drums' places, `relics`, and the chief and the Overlord) (T-120) |

*Choice (the Verdigris Shaft's roster):* the rift keeps its note's Burrow Gnomes, Cairn Golems and Mimic. Family - Goblins' proposal to put the Goblin Hornblower and Sapper there would make three families, past the sheet's limit of two; the Sapper waits for Floor 5 (M6) and the Hornblower for a home.

*Choice (lord waking):* Floor Lords' "Bells numbered from launch" becomes a `phase` per lord, so the schedule needs no launch constant and reads the same on every cluster. The Guild posts it from `lords.json` (C15 M4).

**Code that must change**

- sim: T-113 the sheet and its check, `devices.json` and the four new rift numbers; T-114 `stele` and the offering items; T-115 `marks.json` and the Bastion's sheet; T-116 rift 6 and the Duke; T-117 the Shaft and the warden form's `warden` line; T-118 `rites.json` and the Barrow; T-119 Grusk and the Rimefox; T-120 floors.json `camp`; T-121 and T-122 `lords.json`, the lordstone and regalia entries and essences 1,000 and 1,001; T-123 to T-125 `races.json` and bands.json `blood`.
- net: `content.ts` reads `lords.json` (T-127), the names and lift prices of `rites.json` and `marks.json` (T-128), and the offering items and new rift numbers (T-129).
- chain: the hook reads essence numbers against `LORD_ESSENCE_MIN`, the rainbow rule for warden forms, and the numbers of `rites.json`, `marks.json` and `lords.json` (T-133, T-134); `races.json` for the deal and bloodline constants (T-130, T-131).
- client: T-135 to T-137 ids, names, tells and devices.

## C8. Asset naming (amended 2026-11-27)

`game/assets/sprites/<category>/<id>_<animation>.png`, where `<id>` is the content id from C7.

- Categories: `delver`, `monster`, `boss`, `tiles`, `fx`, `ui`, `icons`.
- **A delver's id is `<race>_<class>`** (for example `delver/dwarf_vanguard_walk.png`): six races by three classes in the slice. The look (0 to 3) is a palette, not a separate sheet.
- **A character portrait** is `ui/portrait_<race>_<class>.png`, 64 × 64, one frame. The server serves it as the Core asset's image (C5), so it must exist for every pair that can be chosen.
- A sheet is a horizontal strip of frames, one row per direction in the order down, side, up. The side row faces right and is mirrored for left.
- `game/assets/sprites/manifest.json` lists every sheet with its frame size, frame count and frames per second.
- The simulation knows only ids. It never loads an image.

**Code that must change**

- client: the delver sheets and the 18 portraits under these names.
- chain: the portrait route reads them from the game directory.

## C9. Character sheet (new 2026-11-27)

What the simulation receives for each party member, in place of a kit. It is derived from the `Character` account (C10) by the server (`server/src/chain/`), read after `begin_descent` confirms, sent to every client in `start` (C4), stored beside the log and pinned by its hash in the log header (C3). It is defined only for a character whose class is chosen.

```json
{ "asset": "<base58 asset address>", "name": "Brannoc", "race": "dwarf", "class": "vanguard", "look": 2,
  "level": 2, "xp": 3,
  "stats": { "ADP": 3, "AGI": 5, "BON": 17, "COG": 4, "CTL": 6, "CUT": 6, "END": 10, "FLX": 3, "FSP": 12,
             "LCK": 3, "MEN": 5, "MR": 1, "MSN": 3, "PAIN": 2, "RES_EARTH": 4, "RES_FIRE": 4,
             "RES_POISON": 3, "SEN_COLD": 2, "SIX": 4, "SOUL": 2, "STR": 11, "VIS": 3, "WGT": 6 },
  "attuned": "cold", "warded": "poison", "zone": "south",
  "firstKills": ["goblin", "goblin_slinger", "razorhound"],
  "essences": [ {"slot": 0, "id": "goblin", "colour": "green", "grade": 9},
                {"slot": 1, "id": "razorhound", "colour": "red", "grade": 9} ],
  "items": [ {"id": "axe_shield", "count": 1}, {"id": "plain_clothes", "count": 1},
             {"id": "torch", "count": 1}, {"id": "ration", "count": 2} ] }
```

(The Dwarf of the Character Creation walk-through after the Lantern Caves, with its level-2 training spent on BON +3. Illustrative.)

| Key | Type | From the account (C10) | Meaning |
|---|---|---|---|
| `asset` | string | `asset`, base58 | The character's id |
| `name` | string | `name`, up to the first zero byte | Shown, and part of the hash |
| `race` | string | `race` → `races.json` by `number` | |
| `class` | string | `class` → `classes.json` by `number` | Weapon, passive and R active |
| `look` | int | `look` | Presentation only; the simulation ignores it |
| `level`, `xp` | int | `level`, `xp` | Slots open and levels rise inside the run as XP lands |
| `stats` | object | `stats[i]` → `stats.json` code `i` | Sub-stat points after training, before essence lines; only codes above 0 |
| `attuned`, `warded` | string | element enumeration | |
| `zone` | string | zone enumeration | The gate on floor 1 |
| `firstKills` | array of strings | each set bit `n` of `first_kills` → the monster with `number` n | In ascending monster number. Drives first-kill XP and first-lesson orbs |
| `essences` | array | each slot with an id above 0 → `{slot, id (essences.json by number), colour (enumeration), grade (printed)}` | In slot order, filled slots only |
| `items` | array | the class's `start` in `classes.json` | The bound kit, weapon first. Item assets carried in join this list later (C10) |

**Canonical form.** Exactly these keys, no others (`Sim.create` refuses any other). Object keys are sorted by the canonical JSON writer; array orders are as stated above. Names are UTF-8 with no control characters (the program refuses them), escaped only for `\` and `"` as `Content.canonical_json` and `canonicalJson` already do.

**Sheet hash** = `SHA-256(canonical_json(sheet) + "#" + str(SIM_VERSION))` over UTF-8 bytes: the same form as the old loadout hash, so both canonical JSON writers are reused. It goes into the log header per slot (C3).

*Choice:* the sheet has no current health. Every descent starts at full health, stamina and soul power; "health is not refilled by training or by a level" (canon section 5) is about health inside a run.

**Code that must change**

- chain: `sheetOf(account)` in `server/src/chain/`, used by `beginDescent`, the character view and the metadata JSON.
- sim: `Delver.from_sheet`, `Content.sheet_hash`, and `baselines.json` in this form.
- net: `nfl.ts` `sheetHash(sheet)`; the relay stores `<run id>.sheets.json`.

### C9 amendment of 2026-11-28 (M2): curses, portals and rift Bells

| Key | Type | From the account (C10 v2) | Meaning |
|---|---|---|---|
| `curses` | int | `curse_stacks` | Persistent curse stacks, 15 to 30. The run starts with them |
| `portals` | array of ints | each set bit n − 1 of `first_portals` → floor n | Floors whose portal the character has opened, ascending. A later first opening pays +2 XP (none opens in M2) |
| `riftBells` | object | each `rift_bells[r]` above 0 → `{rift id: bell id}` | The Bell of the character's last entry into each open rift. It may enter rift r again only from Bell `riftBells[r] + 4` (Rift Rules rule 3) |

All three are optional keys in `Sheet.OPTIONAL_KEYS` (as CR-002's `bar`): absent means 0 or empty, and a sheet whose value would be 0 or empty omits the key, so each character has one canonical sheet.

A mouth refuses the 90-tick channel while any living member is barred by its `riftBells`, and the `channel_refused` event (C1) names who. *Choice:* a party is one simulation and goes in whole (Rift Rules rule 5), so one member's cooldown holds the party back.

**Code that must change**

- chain: T-066 `sheetOf` writes the three keys from Character v2.
- sim: T-048 `Sheet` accepts them; T-051 starts the run with `curses`; T-052 reads `riftBells` and refuses the barred channel; `portals` is read but no portal opens in M2. (Sheets pass through the net lane unchanged.)

### C9 amendment of 2026-11-28 (M3): the items carried in

`items` is now the character's loadout for this descent, which the server writes from C15's `loadoutOf`, no longer the class's `start` every time. An entry is a stack or one piece:

| Key | Type | Meaning |
|---|---|---|
| `id`, `count` | string, int | As before: an `items.json` or `relics.json` id, and the count (1 for a piece) |
| `slot` | string | Where it is worn: `weapon`, `offhand`, `body`, `head`, `hands`, `feet`, `trinket1` or `trinket2`. Absent: carried in the pack |
| `pattern`, `tier` | string, int | A piece of equipment: one of its entry's `patterns`, and tier 1 to 5. Absent on a class weapon and the plain clothes (the bound kit) |
| `wear` | int | Durability left: points for pieces and passive relics, uses for active relics. Absent on what never wears |
| `asset` | string | The item asset's address (C16). Absent on goods and the kit |
| `button` | int | 1 or 2: the stack, or the active relic, on ITEM_1 or ITEM_2 |
| `essence`, `colour` | string | A filled phial's orb |
| `rift` | string | A riftkey's rift |

```json
"items": [ {"id": "axe_shield", "count": 1, "slot": "weapon"},
           {"id": "body", "count": 1, "slot": "body", "pattern": "mail", "tier": 1, "wear": 280},
           {"id": "rimeseal_ring", "count": 1, "slot": "trinket1", "asset": "<base58>", "wear": 58},
           {"id": "small_draught", "count": 2, "button": 1}, {"id": "ration", "count": 2, "button": 2},
           {"id": "torch", "count": 2} ]
```

- **Order:** worn entries in slot order, then the stack on button 1, then button 2, then the rest by `id`, then `asset`, then `wear`. Stacks of one id are one entry. `begin_descent` freezes the item assets in this order (C16).
- **Old sheets stay valid:** an entry without `slot` that is its class's weapon or `plain_clothes` is worn in `weapon` or `body` when no other entry fills that slot, so every M1 and M2 sheet plays as before.
- **`Sheet.check` refuses** an unknown key, id or pattern; a slot its entry cannot fill; two entries in one slot, or a two-handed weapon with an `offhand`; two copies of one relic worn; `button` on an entry that is neither a consumable nor an active relic, or two entries on one button; `asset` on an entry that cannot be an asset (C16). Then `Budget.audit(sheet)` (T-084) refuses a sheet over its band's gear, relic and total budgets, at `Sim.create` and in `resim.gd`.
- **A pool attempt's sheet** holds the worn pieces and relics, and in its pack only the rift's `issue` (C7).
- `wear` is part of the sheet and so of the sheet hash. Its source is the registry (C16).

**Code that must change**

- sim: T-084 the keys, slots, refusals and the audit, with `docs/vectors/audit.json` for the server's port (C15); T-080 `button`; T-085 relic entries; T-086 `wear` at the start; T-087 `essence` and `colour`.
- chain: T-096 `sheetOf` takes `items` from `loadoutOf`.
- net: T-089 `loadoutOf` builds them, a pool's `issue` included; T-093 `wear` from the registry.

### C9 amendment of 2026-11-28 (M4): blood, rites and marks

| Key | Type | From | Meaning |
|---|---|---|---|
| `blood` | object | the `Bloodline` account, or the deal when it has none (C20) | The race mechanic, below. Absent for the races with none in M4 (Humans, Dwarves, Elves) and when every field is empty |
| `rites` | array of strings | each set bit n − 1 of `Character.rites` → the `rites.json` id numbered n | Rites held, ascending number. Their packets add to the stats outside the race ceilings, as essence lines do |
| `marks` | array of strings | each set bit of `Character.marks` → its `marks.json` id | Lasting marks held, ascending number; their packets apply |

`blood` holds only these keys, each omitted when 0, false or empty:

| Race | Keys |
|---|---|
| Barbarian | `marks` (stages 1 to 6), `branch` (`ember`, `iron` or `feral`, from stage 3), `raw` (Raw Mark ticks still to serve on the newest stage) |
| Beastfolk | `clan` (`ember_lynx`, `tar_bear`, `snow_hare`, `slate_wolf`), `called` (true for a Called roll), `pact` (`summon`, `empower`, `sense`), `beast` (stage 1 to 5) |
| Dragonkin | `heart` (`body`, `mind` or `spirit`), `words` (`stay`, `fall`, `burn`, `mend`, in the order learned) |

```json
"blood": {"marks": 3, "branch": "iron", "raw": 21400}
"blood": {"clan": "snow_hare", "called": true, "pact": "summon", "beast": 1}
"blood": {"heart": "body", "words": ["burn"]}
"rites": ["anvil_rite"], "marks": ["forsworn"]
```

The three keys are optional (`Sheet.OPTIONAL_KEYS`), so every M1 to M3 sheet stays valid and keeps its hash. `words` keeps the order learned; every other array keeps its stated order.

**A pool attempt's sheet** carries `blood` at the pool's band: a Barbarian's `marks` is its last set stage, at most the band's `blood.marks`, and `raw` is never written; `beast` is at most the band's `blood.beast`; `words` is cut to the first `blood.words` learned (`bands.json`). Dormant stages are not written, so the sim receives the sheet the pool admits. `rites` and `marks` are written whole.

**`Sheet.check` refuses** a `blood` key that is not its race's, a value out of range, `branch` before stage 3 or missing from it, `beast` without `pact`, `pact` without `called`, and an unknown rite or mark. `Budget.audit` then refuses, in a sealed rift, blood above the race-mechanic cap of that rift's band (ERR_BLOOD), and anywhere rites above 180 bp (ERR_RITES).

*Choice:* a gifted essence (C20) is an ordinary entry of `essences`. The sheet does not say it was a gift: the chain knows, and the sim needs nothing.

*Choice (Raw Mark):* a stage's pain is served only in Bell descents, one tick for each tick alive (Barbarians' open question). Practice writes nothing, and a pool attempt measures the pool's own fight with the stage dormant, so neither serves it.

**Code that must change**

- chain: T-130 `sheetOf` writes `blood`, band-capped for a pool attempt; T-133 `rites` and `marks`.
- sim: T-123 to T-125 `blood` and ERR_BLOOD; T-118 `rites` and ERR_RITES; T-115 `marks`. (Sheets pass through the net lane unchanged.)

## C10. Character account and asset (new 2026-11-27)

Each character is one `Character` account of the `noonfall` program, keyed by its asset address, and (the slice's stretch goal) one Metaplex Core asset at that address in the owner's wallet. The account is what the rules read; the asset is what the wallet shows.

**Addresses**

| Account | Seeds | Created by | Paid by | Closed |
|---|---|---|---|---|
| `WalletRecord` | `["wallet", wallet]` | the wallet's first `roll_character` | the wallet | never |
| asset | `["asset", wallet, index u32]`, where `index` = `WalletRecord.characters` before the roll | `roll_character` (with `core-asset`) | the wallet | never |
| `Character` | `["character", asset]` | `roll_character` | the wallet | never: a dead account is its epitaph |

*Choice:* the asset address is a program address, so the program signs its creation and no extra keypair travels with the transaction, a wallet's characters can be found by counting, and the fallback without Core and the stretch with it share one character id.

**`Character`, 440 bytes** (Borsh, no padding; offsets include Anchor's 8-byte discriminator)

| Offset | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 0 | 8 | discriminator | | |
| 8 | 32 | `asset` | Pubkey | The character's id |
| 40 | 32 | `owner` | Pubkey | The wallet that rolled it; never changes |
| 72 | 4 | `index` | u32 | The wallet's n-th character, from 0 |
| 76 | 1 | `state` | u8 | Below. The server's sweep filters on this byte |
| 77 | 1 | `race` | u8 | 0 until dealt |
| 78 | 1 | `class` | u8 | 0 until chosen |
| 79 | 1 | `level` | u8 | 1 to 10 |
| 80 | 4 | `xp` | u32 | Cumulative |
| 84 | 2 | `training_unspent` | u16 | bp; carries over |
| 86 | 2 | `training_spent` | u16 | bp; unspent + spent = 30 × (level − 1) |
| 88 | 1 | `attuned` | u8 | Element; meaningless until dealt |
| 89 | 1 | `warded` | u8 | Element |
| 90 | 1 | `zone` | u8 | Zone |
| 91 | 1 | `look` | u8 | 0 to 3 |
| 92 | 24 | `name` | [u8; 24] | UTF-8, zero padded |
| 116 | 48 | `stats` | [u8; 48] | Points per sub-stat, dealt plus trained, by index below; 37 used, the rest 0 for the extended sub-stats later |
| 164 | 55 | `essences` | [EssenceSlot; 11] | Slot order |
| 219 | 64 | `first_kills` | [u8; 64] | Bit n (byte n ÷ 8, bit n mod 8, least significant first) set = monster `number` n killed; numbers 1 to 511 |
| 283 | 8 | `commit_slot` | u64 | Set by the roll and any re-commit |
| 291 | 1 | `recommits` | u8 | Public count of re-commits |
| 292 | 8 | `hash_slot` | u64 | The slot whose hash seeded the deal |
| 300 | 32 | `creation_seed` | [u8; 32] | Zero until dealt; anyone can re-deal from it |
| 332 | 8 | `rolled_ts` | i64 | |
| 340 | 2 | `bells_entered` | u16 | The character's age: 12 are a year |
| 342 | 2 | `descents` | u16 | Descents recorded |
| 344 | 1 | `deepest_floor` | u8 | |
| 345 | 8 | `descent_id` | u64 | The run id (its 8 bytes, little-endian) while locked, else 0 |
| 353 | 8 | `descent_ts` | i64 | When the lock began |
| 361 | 8 | `died_slot` | u64 | 0 while alive |
| 369 | 32 | `death_input_hash` | [u8; 32] | The input hash of the run it died in (C3) |
| 401 | 4 | `death_tick` | u32 | |
| 405 | 2 | `death_cause` | u16 | A monster `number`; 32,768 + n for hazard n (later); 0 unknown |
| 407 | 1 | `bump` | u8 | |
| 408 | 32 | `reserved` | [u8; 32] | Zero; room for later fields (heir, Tithe year) without a resize |

`EssenceSlot`, 5 bytes: `id` u16 (an `essences.json` number, 0 = empty), `grade` u8 (printed), `rated` u8, `colour` u8. **The rated grade** is written by the authority in `record_descent` from `essences.json`: a normal essence rates its printed grade, a warden essence two grades better and never better than 1 (Hoarfang, printed 8, rates 6, band II), a floor-lord essence 1 (band V). Pool checks read only `rated`.

**`WalletRecord`, 81 bytes**: discriminator 8, `wallet` Pubkey at 8, `living` Pubkey at 40 (the asset of the wallet's living character, all zero when none), `characters` u32 at 72 (rolled so far), `deaths` u32 at 76, `bump` u8 at 80. A rolled, dealt, alive or descending character is living; only `record_descent` with a death empties `living`.

**Enumerations**

| Field | Values |
|---|---|
| `state` | 0 rolled, 1 dealt, 2 alive, 3 in descent, 4 dead |
| `race` | 1 human, 2 barbarian, 3 dwarf, 4 beastfolk, 5 elf, 6 dragonkin (the draw order of the Races Overview note) |
| `class` | 1 vanguard, 2 striker, 3 ranger, 4 mender, 5 caster |
| element | 0 fire, 1 cold, 2 lightning, 3 earth, 4 poison, 5 holy, 6 dark |
| `zone` | 0 north, 1 east, 2 south, 3 west |
| `colour` | 0 empty, 1 red, 2 orange, 3 gold, 4 yellow, 5 green, 6 blue, 7 navy, 8 violet, 9 white, 10 grey, 11 brown, 12 black, 13 rainbow (a warden essence: every active) |
| stat index | 0 STR, 1 AGI, 2 BON, 3 PR, 4 END, 5 REG, 6 WGT, 7 FLX, 8 VIS, 9 CUT, 10 PAIN, 11 COG, 12 MEN, 13 FSP, 14 SIX, 15 LCK, 16 CTL, 17 ADP, 18 SOUL, 19 SRG, 20 MR, 21 to 27 SEN_FIRE to SEN_DARK, 28 to 34 RES_FIRE to RES_DARK (element order), 35 MSN, 36 RST |

**States**

| State | Entered by | Allowed next |
|---|---|---|
| rolled | `roll_character`, `recommit_character` | `reveal_character`; `recommit_character` once the window has passed |
| dealt | `reveal_character` | `choose_class` |
| alive | `choose_class`, `record_descent` without a death, `abandon_descent` | `train`, `enter_party`, `join_party`, `begin_descent` |
| in descent | `begin_descent` | `record_descent`, `abandon_descent` |
| dead | `record_descent` with a death | nothing, for ever |

**The reveal rule.** Let `target = commit_slot + 2`. The SlotHashes sysvar is read raw (a u64 count, then `(slot u64, hash [u8; 32])` entries, newest first). `RevealTooEarly` if the newest listed slot is below `target`; `RevealExpired` if the oldest listed slot is above `target` (some slot at or after it may have dropped out, about 512 slots or 3 minutes). Otherwise the chosen entry is the listed slot that is the smallest at or above `target` (skipped slots are not listed). `creation_seed = SHA-256("noonfall-create" ‖ asset (32 bytes) ‖ that slot's hash (32 bytes))`, the prefix being 15 ASCII bytes. Re-commit is the authority's alone: once the slot hash is public anyone can compute the deal before it is revealed, so an owner who could re-commit could reroll.

**The deal** is the Character Creation note's, run in Rust in `reveal_character`. Streams `race`, `deal` and `zone`: `d = SHA-256(creation_seed ‖ name)` with the name in ASCII; the initial state is bytes 0 to 7 of `d` and the stream selector bytes 8 to 15, both u64 little-endian, seeded as `Rng.seeded(state, selector)` in `game/sim/rng.gd` (PCG-XSH-RR). `rand(n)` is the next output modulo n. The test vector `docs/vectors/deal.json` fixes several creation seeds and their whole deals; the Rust program and any GDScript port (the Margin Rule test deals 200 legal characters) must reproduce it.

**The Core asset** (feature `core-asset`, the slice's stretch goal). Created in `roll_character` by CPI to Metaplex Core `create_v2`, signed by the asset PDA: owner the wallet; update authority the `Config` PDA; name `Unrevealed delver`, set to the chosen name by `choose_class`; `uri` = `METADATA_BASE` + asset + `/metadata.json` (C5); one plugin, **Permanent Freeze Delegate** `{frozen: true}` with the `Config` PDA as authority. With no transfer or burn delegate, and a permanent freeze that nothing thaws, the asset can never leave the wallet or be burnt: soulbound alive and dead, and the frozen asset is the epitaph. **Fallback without the feature:** no account exists at the asset address; the character is the program account only, shown in the game and by the metadata route, and a later instruction can mint the asset at the same address.

**Rent** at (128 + bytes) × 6,960 lamports: `Character` 3,953,280; `WalletRecord` 1,454,640 on the first roll only; a Core asset of about 250 bytes about 2,630,880. A first roll without the asset is 5,407,920 lamports plus the fee, the canon's "about 0.005 SOL"; a later roll is about 0.004 SOL, and the asset adds about 0.0026.

**Item assets** (design only; the slice mints at most the stretch relic and carries no asset in). Tier-2+ equipment, relics, riftkeys and essence phials (`items.json` `asset` 1) are Core assets at `["item", character asset, descents u16, n u8]` (the finder's character, its descent count, the item's place in the record), minted by `record_descent` to the holder's wallet in one Noonfall items collection, update authority the `Config` PDA, with **Permanent Freeze** (unfrozen at mint), **Permanent Burn** and **Permanent Transfer Delegates** held by the `Config` PDA, the Royalties plugin of the Trade Fee note (500 basis points) and an Attributes plugin (item number, tier, wear, origin). The rent comes from the holder's purse, a system-owned PDA `["purse", wallet]` the owner funds; when it is short the item is owed off chain and minted once it is funded, and a burnt item's rent returns to the purse. An item asset carried into a descent is listed in the sheet's `items` with its `asset` and frozen by `begin_descent`. `record_descent` settles each: carried out by its owner, thawed; left in remains, burnt; picked up from remains by another delver who carries it out, transferred to that delver's wallet and thawed. A new find left in remains never mints. A pool attempt refuses an item above the band's tier.

**The Wallet autoload** (`game/autoload/wallet.gd`, chain lane). The client lane calls only these; every function that talks to the wallet or the server is a coroutine (`await`).

```gdscript
signal connected(public_key: String)
signal disconnected()
signal character_changed(asset: String)        # after any transaction or reveal that touched it

var public_key: String = ""
var session: String = ""                       # the C5 session, "" until sign_in()

func is_available() -> bool
func is_connected_to_wallet() -> bool
func connect_wallet() -> void
func sign_and_send(transaction_base64: String) -> String      # the signature, or "" if refused
func sign_message(text: String) -> String                     # base58 ed25519 signature, or ""
func sign_in() -> bool                                         # signs the C5 sign-in text, fills `session`
func living_character() -> Dictionary                          # the C5 character view, or {} if none
func character(asset: String) -> Dictionary                    # the C5 character view, or {}
func roll_character() -> String                                # signs and sends the roll, nudges the reveal; the asset, or ""
func await_deal(asset: String, timeout_s: int = 60) -> Dictionary   # the view once dealt, or {} on timeout
func choose_class(asset: String, class_id: String, name: String, look: int) -> bool
func train(asset: String, spend: Dictionary) -> bool          # spend = {"BON": 3}
```

**Code that must change**

- chain: the program (C6), the server side (C5), and `wallet.gd` with this surface over the browser wallet bridge.
- client: the roll, reveal, class, training and epitaph screens, built against this surface.

### C10 amendment of 2026-11-28 (M2): Character v2

*Choice:* v2 grows the account by realloc to 600 bytes rather than spending the 32 reserved bytes: the heir alone (M3) needs a 32-byte key, and the per-rift Bell table needs 128. Offsets 0 to 439 keep their v1 meaning, so the sweep on `state` and every v1 reader still work, and a reader tells v1 from v2 by the account's length.

| Offset | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 440 | 1 | `version` | u8 | 2 |
| 441 | 2 | `first_portals` | u16 | Bit n − 1 set: the character has opened floor n's portal (floors 1 to 10; bit 10 is kept for the Undercroft's door) |
| 443 | 1 | `curse_stacks` | u8 | Persistent curse stacks: 0, or 15 to 30 |
| 444 | 4 | `last_bell` | u32 | The last Bell recorded, so `bells_entered` counts each Bell once |
| 448 | 128 | `rift_bells` | [u32; 32] | By open-rift number 1 to 31 (0 unused): the Bell of the character's last entry, 0 for never |
| 576 | 24 | `reserved_v2` | [u8; 24] | Zero |

v1's `reserved` bytes at 408 stay for the heir and the Tithe year (M3). **Curses:** stacks under 15 fade at Noonfall; at 15 or more the character keeps them all until cured, to a limit of 30, Withered meanwhile (every Body sub-stat counts 90%); a delver adds n × (100 − MR ÷ 2) ÷ 100 stacks, at least 1, for a source of n (the decision of T-047, now in Hazards, Status Effects and Stats and Sub-stats).

`death_cause` (offset 405) is now: a monster `number` 1 to 511; 32,768 + n for trap n (`traps.json`); 49,152 + n for field effect n (`fields.json`); 0 unknown.

**Rent** of a v2 `Character`: (128 + 600) × 6,960 = 5,066,880 lamports, so a first roll with its `WalletRecord` is 6,521,520 lamports (about 0.0065 SOL; canon section 10 now says so). Migrating a v1 account costs the authority 160 × 6,960 = 1,113,600.

The character view (C5) gains `"version"`, `"curses"`, `"portals"` (floor numbers), `"riftBells"` (`{rift id: bell}`) and `"lastBell"`.

**Code that must change**

- chain: T-066 the v2 layout, `migrate_character`, `roll_character` at 600 bytes, the view and `sheetOf` with the new fields, and the death-cause decoding; T-071 the version byte.
- client: T-077 and T-073 show the curses and the character's new state from the view.

### C10 amendment of 2026-11-28 (M3): the heir, the temple, the Tithe, carried items, purses and lineage

There is no realloc. The M3 fields use v1's reserved bytes and v2's, which every account already holds as zeros, so an existing v2 account reads as no heir named, no deletion, no Tithe settled and nothing carried. `version` stays 2.

| Offset | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 408 | 32 | `heir` | Pubkey | The wallet named as heir; all zero = the owner's own wallet |
| 576 | 1 | `deletions` | u8 | Essences deleted at the temple; the next costs 50,000 × 2^deletions |
| 577 | 2 | `tithe_year` | u16 | The last Tithe year settled, paid or deferred; 0 for none |
| 579 | 1 | `tithe_flags` | u8 | Bit 0: year `tithe_year` was deferred and is still owed |
| 580 | 1 | `tithe_deferrals` | u8 | Deferrals used in its life |
| 581 | 1 | `carried` | u8 | The item assets `begin_descent` froze, 0 to 8 |
| 582 | 16 | `carried_hash` | [u8; 16] | The first 16 bytes of SHA-256 of their 32-byte addresses in sheet order; zero when none |
| 598 | 2 | `reserved_v3` | [u8; 2] | Zero |

*Choice:* `begin_descent` keeps a hash of what it froze, not the list, because eight addresses are 256 bytes. `record_descent` and `abandon_descent` must name the same assets in the same order, so the authority cannot settle an asset that was not carried in, and anyone abandoning after 7,200 seconds frees exactly those.

*Choice:* the parent link lives in a `Lineage` account keyed by the parent, not in the child. The heir takes v1's 32 reserved bytes and v2's 24 hold the rest, so a parent key in the child would need a third realloc, and marking the dead parent would break G5.

**Addresses**

| Account | Seeds | Created by | Paid by | Closed |
|---|---|---|---|---|
| purse | `["purse", wallet]` | anyone's transfer to it: a system account with no data (CR-009) | the wallet, or anyone | never by the program; `withdraw_purse` empties it |
| items collection | `["items"]` | `create_item_collection` (CR-009) | the authority | never |
| item asset | `["item", character asset, descents u16 LE, place u8]` | `record_descent` | the holder's purse | burnt by `record_descent` or `burn_item` |
| `Listing` | `["listing", asset]` | `list_item` | the seller | `settle_sale`, `delist` |
| `Lineage` | `["lineage", parent asset]` | `roll_character` with a parent | the rolling wallet | never |

In an item address, `descents` is the finder's `Character.descents` after the record that found it (the descent's number, from 1) and `place` the find's index in that record's `items`, as CR-009 has it. An owed find keeps the address of the record that found it, whichever later record mints it.

**Death causes:** 65,280 to 65,535 are deaths in the city: 65,281 condemned for the Tithe, 65,282 surrendered, and 65,283 kept for the Barbarian's Last Gift (M4). Field effects therefore stay below 49,152 + 16,128.

**States:** an alive character may also `name_heir`, `delete_essence`, `cure_curses`, sell through `list_item` and be condemned; `record_tithe` writes it alive or in a descent. A dead character is written by nothing.

**The Wallet autoload** gains:

```gdscript
func items() -> Array                                    # the wallet's item views (C5)
func purse() -> Dictionary                               # {"address", "lamports", "mints"}
func fund_purse(lamports: int) -> bool
func withdraw_purse(lamports: int) -> bool
func name_heir(asset: String, heir: String) -> bool
func list_item(character: String, item: String, price: int) -> String   # the listing id once list_item confirms, or ""
func delist_item(item: String) -> bool                   # the owner's own delist, with no server
func sign_burn(item: String, why: String) -> bool        # "salvage" or "assay" (C15)
func surrender(asset: String, typed_name: String) -> bool
```

**Code that must change**

- chain: T-098 `deletions`, the Tithe fields, the city causes and `surrender`; T-099 `heir`, `Lineage` and `name_heir`; T-096 `carried` and `carried_hash`; T-095 the purse and item addresses; T-097 `Listing`; T-100 the autoload's `items`, `purse`, `fund_purse`, `withdraw_purse`, `list_item`, `delist_item` and `sign_burn`.
- client: T-102 the purse and the heir on the bank panel; T-106 the wallet's items and the owner's own delist; T-108 the condemned and surrendered epitaphs.

### C10 amendment of 2026-11-28 (M4): rites, lasting marks, the deal v2 and the new accounts

There is no realloc. The two bytes of `reserved_v3` take the rites and the marks, so every existing v2 account reads as none held, and `version` stays 2. **Character v2 now has no reserved byte left:** the next per-character field goes into the `Bloodline`'s 65 reserved bytes (C20) or a v3 realloc.

| Offset | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 598 | 1 | `rites` | u8 | Bit n − 1 set: rite n of `rites.json` taken, for life |
| 599 | 1 | `marks` | u8 | Bit n − 1 set: lasting mark n of `marks.json` held until lifted |

**The deal v2** (`reveal_character`, for `hash_slot` ≥ `DEAL_V2_SLOT`). The streams `race`, `deal` and `zone` as before, and a fourth, **`bloodline`**: d = SHA-256(creation_seed ‖ "bloodline"), seeded the same way. Humans, Barbarians, Dwarves and Elves are dealt exactly as by v1, draw for draw.

1. **Race**, as before.
2. **A Beastfolk only:** `clan = bloodline.rand(100) ÷ 25 + 1` (1 Ember Lynx, 2 Tar Bear, 3 Snow Hare, 4 Slate Wolf), then `called = bloodline.rand(100) < 40`.
3. **Floors**, as before; then a Beastfolk's clan packet is **added on top of them**, from the same chips: 2 chips, VIS +4, BON +2, SIX +4 or END +4.
4. **Marks and talents**, as before.
5. **The rest of the chips**, as before, less 4 for a Called Beastfolk (the pact seed, shown as "Pact 4") and less 9 for a Dragonkin (the heart reserve).
6. **Zone**, as before.

A Beastfolk's third `bloodline` draw, `rand(100)`, is its pact's type, which the program reads at the pact rite (C20): 0 to 33 summon, 34 to 66 empower, 67 to 99 sense. Nothing stores clan, called or type at the deal: anyone recomputes them from `creation_seed`, and `open_bloodline` copies the first two. A character dealt below `DEAL_V2_SLOT` (devnet only) keeps its v1 deal: a Beastfolk has its clan's sense but no clan packet and is Uncalled, and a Dragonkin has no heart reserve.

*Choice:* the new draws have their own stream, so the deal of the other four races and every one of their vectors is unchanged. The clan packet is added on top, so it is worth exactly its 20 bp; as a floor, an existing floor could swallow it (VIS 4 against the common VIS 2 would be worth 10). Races Overview's Spirit range describes the same split, so the pact seed is simply 4 fewer chips. Beastfolk and Character Creation now say so.

**Addresses**

| Account | Seeds | Created by | Paid by | Closed |
|---|---|---|---|---|
| `Bloodline` | `["bloodline", asset]` | `open_bloodline` | the owner | never |
| `Gift` | `["gift", giver asset]` | `last_gift` | the giver's owner | never |
| `LordFirst` | `["lord", lord u8]` | `record_lord_first` | the authority | never |

**Rent** at (128 + bytes) × 6,960: `Bloodline` 1,781,760; `Gift` 1,691,280; `LordFirst` 2,394,240.

**States:** an alive character may also `open_bloodline`, `set_heart`, be written by `write_bloodline` and `lift_mark`, and make a `last_gift`, which leaves it dead with cause 65,283.

The character view (C5) gains `"blood"`, `"rites"`, `"marks"` and `"gift"`.

**The Wallet autoload** gains:

```gdscript
func open_bloodline(asset: String) -> bool
func set_heart(asset: String, heart_set: String) -> bool          # "body", "mind" or "spirit"
func last_gift(asset: String, slot: int, typed_name: String) -> bool
```

**Code that must change**

- chain: T-131 the deal v2 and `DEAL_V2_SLOT`; T-133 `rites` and `marks`; T-130 `Bloodline` and the autoload's `open_bloodline` and `set_heart`; T-132 `Gift` and `last_gift`; T-134 `LordFirst`.
- sim: T-124 `deal.gd` v2 against the new vectors.
- client: T-137 the bloodline and gift screens; T-135 the Mark on the character card.

## C11. Descent result (new 2026-11-27)

What the simulation reports per delver when a run ends, how the verifier hands it to the chain hook, and what `record_descent` receives.

**In `Sim.result()` and `result.json`**, `delvers` has one entry per slot:

```json
{ "slot": 0, "asset": "<base58>", "xpGained": 6, "xp": 9, "level": 3,
  "firstKills": ["yeti"],
  "essences": [ {"slot": 2, "id": "hoarfang", "colour": "rainbow", "grade": 8} ],
  "alive": true, "death": null }
```

(A level-2 delver of the Rimehollow: the Yeti's first kill pays 3 and Hoarfang 3, level 3 opens a third slot, and the warden's orb is taken in the spoils window. A delver who fell has `"alive": false, "death": {"tick": 4512, "cause": "hoarfang"}`.)

| Key | Meaning |
|---|---|
| `slot`, `asset` | From the config and the sheet |
| `xpGained`, `xp`, `level` | XP earned in this run, the new total, the level at the end |
| `firstKills` | Monster ids first killed in this run (none already in the sheet), ascending monster number |
| `essences` | Essences absorbed in this run: the essence slot filled, id, colour, printed grade |
| `alive` | True if standing when the run ended (a floor's timer returns the living to the city) |
| `death` | `null`, or the tick of death and the content id of what killed it |

And `items`, one entry per mintable item (`items.json` `asset` 1) in the run, in entity id order: `{"id", "asset": "<base58>" | null, "holder": slot | -1}`. `asset` is set for an item asset carried in and null for a new find; `holder` is the slot carrying it at the end, −1 in remains. In the slice the list holds at most Hoarfang's relic (the stretch); in a sealed rift items exist only through the spoils window, so a wipe or an enrage lists none.

**From the verifier to the chain.** `verify.ts` reads `result.json` and, for a `verified` or `rejected` run that is not practice, calls `onRunVerified` with `delvers`, `items`, `clearTick`, the sheets and the rift. The chain hook builds one `DescentRecord` per delver, adding what the simulation does not know: the essence numbers and rated grades (`essences.json`), the monster numbers, and from `rifts.json` the floor and whether a Bell was entered. For a pool run that ranks, `post_clear` is sent first with `ticks` = `clearTick`; then one `record_descent` per character, several to a transaction where they fit. A retry after success fails with `NotInDescent`, which the hook reads as done.

```rust
pub struct DescentRecord {
    pub descent_id: u64,               // the run id's 8 bytes, little-endian (begin_descent's)
    pub input_hash: [u8; 32],          // C3
    pub xp_gained: u32,
    pub level: u8,                     // the program checks it against its own XP table
    pub first_kills: Vec<u16>,         // monster numbers, new only, ascending; at most 64
    pub essences: Vec<EssenceIn>,      // { slot: u8, id: u16, grade: u8, rated: u8, colour: u8 }; at most 11
    pub bells: u8,                     // 1 when the rift's kind is "floor", else 0
    pub floor: u8,                     // the rift's floor; kept as deepest_floor when larger
    pub death: Option<DeathIn>,        // { tick: u32, cause: u16 }
    pub items: Vec<ItemOut>,           // { id: u16, asset: Option<Pubkey> } carried out by this delver; at most 8; empty until item assets ship
}
```

| C11 field | `DescentRecord` field |
|---|---|
| `xpGained`, `level` | `xp_gained`, `level` |
| `firstKills` (ids) | `first_kills` (`monsters.json` numbers) |
| `essences` | `essences`, with `id` → number and `rated` from `kind` and `grade` |
| `death.tick`, `death.cause` | `death.tick`, `death.cause` (monster number) |
| the rift | `bells`, `floor` |
| `items` held by this slot and alive | `items` |

A `void` run calls `onRunVoid`, which sends `abandon_descent` for every locked character: nothing gained, nothing lost. A practice run sends nothing.

**Code that must change**

- sim: the per-delver tracking, `result()` and `resim.gd` output as above.
- net: `verify.ts` passes `delvers`, `items`, `clearTick`, the sheets and the rift on; `runs.ts` stores them.
- chain: `onRunVerified` and `onRunVoid` build and send `post_clear`, `record_descent` and `abandon_descent`.

### C11 amendment of 2026-11-28 (M2): the haul, curses, portals, rifts, contribution and idle

Each `delvers` entry gains:

```json
{ "shards": 4210, "portals": [], "curses": 0, "rifts": ["rimehollow"],
  "contribution": {"damage": 1840, "healing": 0, "blocked": 312}, "idle": false }
```

| Key | Meaning |
|---|---|
| `shards` | Noonshards carried out: what a living delver holds at Noonfall or at the end of a sealed run; 0 for the dead, whose haul is lost until remains exist (M3) |
| `portals` | Floors whose portal it opened for the first time in this run, ascending (empty in M2) |
| `curses` | Its persistent stacks after the run: 0 if it held under 15 at the end, else 15 to 30; for the dead, the stacks at death |
| `rifts` | Open rifts it entered in this run, in order of entry |
| `contribution` | HP of damage dealt, of healing given and of damage blocked under Guard |
| `idle` | It held the neutral record for 900 consecutive ticks while alive (Anti-bot and Anti-collusion). *Amended 2026-11-29 (lead, after nutsa's local validator rehearsal):* ticks inside a spoils window never count and the run of neutral ticks starts again after it, so a delver who stands by while the party loots after a kill is not idle (two Hoarfang clears were rejected this way, runs e739652c95b03206 and 23d4139f96ec86f7) |

The result gains `bell`, `floor`, `opening`, `rifts`, `idle` and `ignoredStamps` (C1). A warden's three rolls are reported in the result's `rifts[].rolls`; the relic and the riftkey become items in M3 (C16), so `items` stays as in M1.

**DescentRecord v2**

```rust
pub struct DescentRecord {
    pub descent_id: u64,
    pub input_hash: [u8; 32],
    pub xp_gained: u32,                // includes +2 for each first portal
    pub level: u8,
    pub first_kills: Vec<u16>,
    pub essences: Vec<EssenceIn>,
    pub bell_id: u32,                  // the Bell entered; 0 for a rift run. Replaces v1's `bells`
    pub floor: u8,                     // the deepest floor reached (the result's `floor`, or the rift's)
    pub portals: u16,                  // bit n - 1: floor n's portal first opened in this run
    pub curses: u8,                    // C11 `curses`
    pub rifts: Vec<u8>,                // open-rift numbers entered, at most 8; empty when bell_id is 0
    pub death: Option<DeathIn>,        // cause encoded as in C10
    pub items: Vec<ItemOut>,           // empty until item assets ship
}
```

`shards`, `contribution` and `idle` stay off chain: the shard credit (T-063, C14) and the anti-bot checks (T-064) read them from the result.

**Code that must change**

- sim: T-055 `shards`, `contribution` and `idle`; T-051 `curses`; T-052 `rifts`; T-048 `bell` and `floor`.
- net: T-063 credits the living delvers' `shards` after a `verified` or `rejected` verdict; T-064 reads `idle` and `contribution`; `runs.ts` stores the new keys.
- chain: T-066 builds DescentRecord v2 from `VerifiedRun`.
- client: T-077 the haul screen from `delvers`.

### C11 amendment of 2026-11-28 (M3): pieces and goods carried out

`items` now lists every piece and object of the run: equipment other than the bound kit, relics, riftkeys and filled phials, carried in or found, in entity id order (the carried-in pieces take the first entity ids, in slot order, then in sheet order). Each entry keeps M1's keys and gains more:

```json
{ "id": "rimeseal_ring", "asset": "<base58>", "from": 0, "index": 2, "holder": 1, "taken": 0, "wear": 57, "wearSpent": 1 }
{ "id": "body", "pattern": "mail", "tier": 2, "asset": null, "from": -1, "index": -1, "holder": 1, "taken": -1, "wear": 400, "wearSpent": 0 }
```

| Key | Meaning |
|---|---|
| `pattern`, `tier`; `essence`, `colour`; `rift` | As in the sheet (C9). A phial filled in this run is a find (an empty phial is a stack in `goods`); one opened is not carried out |
| `from`, `index` | The slot that carried it in and its place in that sheet's `items`; −1 and −1 for a find |
| `holder` | As before: the living slot carrying it at the end; −1 when it is not carried out |
| `taken` | The slot from whose remains `holder` took it; −1 if it never lay in remains |
| `wear`, `wearSpent` | Durability left at the end, and spent in this run; absent on what never wears |

Each `delvers` entry gains `goods`: `[{"id", "count"}]`, the stacks a living delver carries out (consumables, materials, empty phials) by ascending id, and `[]` for the dead. Shards stay `shards` (M2); a dead mate's purse taken in the run is already in the taker's.

**What each entry becomes** (the server decides, T-093; the chain writes it, C16):

| In the result | Becomes |
|---|---|
| a find, `holder` ≥ 0, an asset by C16 | minted to the holder's wallet in the holder's record, or owed |
| a find, `holder` ≥ 0, a good (a tier-1 piece) | a good in the holder's pack |
| carried in, its carrier alive and `holder` ≥ 0 | kept, and an asset thawed; burnt instead when `wear` is 0 and its three repairs are spent (the final break) |
| carried in by a delver who died, `taken` ≥ 0 and `holder` ≥ 0 | held at the Guild for the finder's choice (C19); a sealed heirloom can only be returned |
| carried in by a delver who died in a sealed rift | held at the Guild for its heir, redeemed at 20% (C19) |
| `holder` −1 | lost: an asset burnt, a good destroyed |

**DescentRecord** keeps its v2 layout, and `items` becomes M3's `Vec<ItemOut>` (C6): first one entry for each asset the delver carried in (thaw, guild or burn, in sheet order), then its finds (mint or owe), then the owed finds of earlier records that its wallet's purse can now pay (action 6), at most eight mints in all. A find beyond them is owed with no entry, taking the places after the record's last entry, and mints in a later record like any owed find.

**Code that must change**

- sim: T-086 `from`, `index`, `taken`, `wear`, `wearSpent` and `goods`; T-085 finds and relics in `items`; T-087 phials; each in `resim.gd`'s output.
- net: T-093 the registry and the item actions from `items`; T-089 `goods` back into the pack.
- chain: T-095 mint, owe and the owed mints; T-096 thaw, guild and burn.
- client: T-104 the wear and goods after a run.

### C11 amendment of 2026-11-28 (M4): rites, marks, Raw Mark, lords, upgrades and keyed rifts

Each `delvers` entry gains:

| Key | Meaning |
|---|---|
| `rites` | `rites.json` ids taken in this run, ascending number |
| `marks` | `marks.json` ids earned in this run (the Forsworn Mark: it left the Bastion with 15 stacks) |
| `rawServed` | Raw Mark ticks served in this run (a Bell descent, alive); 0 otherwise |

An `essences` entry may name a slot the sheet already fills: that is an upgrade, a rainbow orb of the essence the slot holds (Warden and Floor-Lord Essences), with colour `rainbow`. The result gains `stele` and `lords` (C1 M4), and `rifts[]` entries gain `keyed`. `items` gains regalia and lordstones, found or carried, with `seized` (true when the kill had no writ: carried out, then taken by the Guild at the gate). A carried lordstone spent on a rift has `holder` −1. Offerings are goods and come back in `goods`.

**What each new entry becomes** (the server decides, T-127 and T-093; the chain writes it, C16 M4):

| In the result | Becomes |
|---|---|
| a regalia or lordstone find, `holder` ≥ 0, `seized` false | minted to the holder's wallet, or owed |
| the same with `seized` true | nothing: a registry row `seized` only |
| a carried lordstone spent on a rift (`holder` −1) | burnt |
| an offering in `goods` | a good in the pack |

**DescentRecord v3**

```rust
pub struct DescentRecord {
    pub descent_id: u64,
    pub input_hash: [u8; 32],
    pub xp_gained: u32,                // includes +15 for each lord first killed
    pub level: u8,
    pub first_kills: Vec<u16>,         // a lord's first kill is its monster number, as any monster's
    pub essences: Vec<EssenceIn>,      // an upgrade names a filled slot with colour 13; a lord's essence has id >= 1,000
    pub bell_id: u32,
    pub floor: u8,
    pub portals: u16,
    pub curses: u8,
    pub rifts: Vec<u8>,
    pub rifts_lordstone: u8,           // bit i: rifts[i] was opened by a lordstone (no three-Bell check, rift_bells unchanged)
    pub rites: u8,                     // C11 rites as bits of their rites.json numbers; none already held
    pub marks: u8,                     // C11 marks as bits of their marks.json numbers
    pub raw_served: u32,               // C11 rawServed
    pub death: Option<DeathIn>,
    pub items: Vec<ItemOut>,           // M3's, with ItemRef kinds 5 and 6 (C16 M4)
}
```

*Choice:* lord first kills need nothing new per character. A lord is a monster with a number, so its first kill is a `first_kills` bit and its +15 is in `xp_gained` (the sim's `xp` with why `lord`). The world's first kill of each lord is the `LordFirst` record (C6 M4), sent after the verdict of a writ kill.

**Code that must change**

- sim: T-118 `rites`; T-115 `marks`; T-117 the upgrade; T-123 `rawServed`; T-121 the trophies, `seized`, `keyed` and `lords`; T-114 `stele`; each in `resim.gd`'s output.
- net: T-127 seized trophies in the registry and `recordLordFirst`; T-129 offerings back into the pack.
- chain: T-133 DescentRecord v3 and the upgrade; T-134 kinds 5 and 6.
- client: T-136 trophies and seizure after a run; T-137 Raw Mark served.

## C12. Bell schedule and seeds (new 2026-11-28)

The Hollow opens every 30 minutes on one seed. This contract fixes the clock and the gate, the floors' close ticks, the seed tree, what each party receives, the rift opening, the salt, and when a seed is committed and revealed. Owner: net (the relay and the seed scheduler). The simulation, the chain (the `Bell` account, C6) and the client read it.

**The clock**

| Name | Rule |
|---|---|
| `bell_id` | floor(unix seconds ÷ 1,800). Bell b rings at b × 1,800 s UTC, on the hour and the half hour |
| Bell tick | floor(milliseconds since the ring × 30 ÷ 1,000). The relay reads it once per party, at `start` |
| The gate | open for Bell ticks 0 to 8,999 (the first 300 s). Only then does the relay start a Bell party (C4) |
| `bell_offset` | the Bell tick at which the relay sends `start` (its `t0`); sim tick k is Bell tick `bell_offset + k` |
| Close tick | `floors.json` `close_tick`, counted from the ring, as below |

| Floor | 1 | 2 | 3 | 4 | 5 | Undercroft | 6 | 7 | 8 to 10 |
|---|---|---|---|---|---|---|---|---|---|
| `close_tick` | 21,600 | 28,800 | 36,000 | 45,000 | 54,000 | 54,000 | 72,000 | 90,000 | 108,000 |

A party on floor n plays to sim tick `close_tick − bell_offset`, where Noonfall falls (C1). After `start` nothing reads a wall clock: the relay's schedule runs from `t0` as before (C4). *Worked example:* a party through the gate at 4:00 has `bell_offset` 7,200 and plays 21,600 − 7,200 = 14,400 ticks of Floor 1; its HUD starts at 8:00. Rift runs (practice rooms, the slice's rift 2, sealed pool attempts) ignore the Bell and keep their own `time_limit`.

**The seed tree.** `child(parent, label) = SHA-256(parent ‖ label)`, the label in ASCII, numbers in decimal without padding.

```
bell seed = HMAC-SHA256(SEED_SECRET, "bell:" + bell_id)
├─ floor:<n>                          the floor seed: shared, sent to each party that enters floor n
│  ├─ zone:<id>                       layout and spawns of a zone: north, east, south, west, centre, edge
│  │  └─ room:<i>                     layout and spawns of the zone's room i, i in cell-index order
│  ├─ start:<party>                   a Tethered party's start room
│  ├─ start:<party>:<slot>            an untethered member's start room
│  └─ rifts                           the floor's rift opening (below)
├─ party:<party>                      the party seed: private, sent only to that party
│  └─ floor:<n>                       seeds loot, crit:<slot> and ai on floor n (Rng.stream, Rng.slot_stream)
├─ salt:<party>                       the party's salt key: never sent to a client
├─ warden:<rift>:<opening>:<party>    the three warden draws (C13)
└─ events                             the Bell's world events (a later milestone)
```

`<party>` is the **party id**: the base58 asset of the party's slot-0 character. *Choice:* a character enters a Bell once, so the id is unique within the Bell, and the server cannot choose a party's luck by choosing its id.

`layout` and `spawns` come from shared seeds, so every party of a Bell walks the same rooms and meets the same packs; `loot`, `crit` and `ai` come from the party seed, so each party has its own dice (Seeded Generation rule 6). Below the floor seed the tree is read only by the simulation; it is written here so the notes and the vectors agree. The server derives only the bell, floor, party, salt, rifts and warden nodes.

**What each party receives:** in `start` (C4), the seed of the floor it enters and its own party seed. Never the bell seed, another party's seed or a salt key. *Choice:* a client gets the whole floor seed at the gate, not each zone's seed as its party enters (Seeded Generation rule 7). Players of a Bell share routes anyway, the private dice are out of reach either way, and seeds on zone entry would need a stamped seed and a simulation that waits at zone borders. A deeper floor's seed (portals, M3) will reach the party as a stamp when it opens the portal (a C13 kind to come).

**Starts.** Each delver's zone is the one dealt at its roll (C9 `zone`), for life. A Tethered party starts in slot 0's zone, in the edge room drawn from `start:<party>`, all within 48 px; an untethered member starts in its own zone, in the edge room drawn from `start:<party>:<slot>`. Every party is Tethered in M2 (the Guild sells the Tether in M3). *Choice:* Character Creation (the zone is the character's gate for life, a Tether moves the party to its leader's gate) wins over the per-Bell zone draw of Parties and Tether and Seeded Generation, which now say so; the room is still drawn each Bell.

**The rift opening** (Rift Rules) uses `o = child(floor seed, "rifts")`, with u(i) = bytes 4i to 4i + 3 of `o` as a u32 LE:

1. A rift opens when u(0) mod 100 < the floor's `rift_chance` (Floor 1: 60).
2. The eligible rifts are the `rifts.json` entries of this floor with `weight` above 0 and their bit clear in `rift_cooldown`, in ascending `number`; W is their total weight, and with W = 0 nothing opens. With r = u(1) mod W, the first eligible rift whose running total of weight exceeds r opens.
3. Quake tick, a Bell tick: `close × 10 ÷ 100 + u(2) mod (close × 20 ÷ 100 + 1)`; on Floor 1, 2,160 to 6,480.
4. Anchor: u(3) mod the number of the floor's rift anchors, in the order `floors.json` and the generator list them (T-049).

`rift_cooldown` of Bell b is the mask of the rifts that opened (steps 1 and 2) in Bells b − 1, b − 2 and b − 3, whether or not anyone played them. The server keeps that record (T-058) and gives every party of the Bell the same mask; after the reveals anyone can rebuild it. A character's own three-Bell rule is its sheet's `riftBells` (C9). A Stele offering (M3) changes only that party's copy, never the record. *Choice:* the opening is drawn from hash bytes, not from a generator stream, so the server keeps the three-Bell record without running the simulation and both lanes test the same vector.

**The salt.** `salt_key = child(bell seed, "salt:<party>")`; the salt of tick n is the first 4 bytes of `HMAC-SHA256(salt_key, u32le(n))`. A Bell descent is salted (C3 flag bit 2): each TICK frame carries its tick's salt (C13), and on its first draw in a salted tick n the `loot` stream, and each slot's `crit:<slot>` stream, is re-seeded as `Rng.seeded(decode_s64(SHA-256(party floor seed ‖ name ‖ u32le(n) ‖ salt), 0), stream id)`, where the party floor seed is `child(party seed, "floor:<n>")` and `name` is `loot` or `crit:<slot>` in ASCII. A client sends its inputs for tick n before it can know that salt, so it cannot see whether a kill on tick n rolls an essence. Pool attempts stay unsalted in M2: their salt could only be checked once a key outside the pool seed is published, which C26 (M9) takes up before real stakes.

**Commit and reveal**

| What | When | Where |
|---|---|---|
| The commitment, SHA-256(bell seed) | no later than the ring of Bell b − 1, 1,800 s ahead | `GET /api/bells/:id` (C5) and the `Bell` account through `commit_bell` (C6), which refuses once Bell b has rung |
| The bell seed | at b × 1,800 + 1,800 s: the ring of Bell b + 1, when b's last rebuilt floor (5 and the Undercroft, 54,000) has closed | `GET /api/bells/:id` and `reveal_bell`, which checks the hash and the time |

After the reveal anyone can derive every floor seed, party seed, salt and warden draw of the Bell, rebuild its rift record and re-run any of its logs (C5 `--bell-seed`). The secret rotates each season, the first commitments under the new secret published before the change (T-058). Floors 6 and deeper (M7) outlast this reveal and will need their own seeds (C25).

**Vectors:** `docs/vectors/bell.json`, written by sim (T-048) and checked by net (T-058) and chain (T-067): with `SEED_SECRET` `"noonfall example secret"` and Bell 987,654, the bell seed and its commitment, `floor:1`, the party seed and salt key for one party id, the salts of ticks 1 to 3, the Floor-1 opening with cooldown 0 and again with the opened rift's bit set, and one set of warden draws.

**Code that must change**

- net: T-057 the clock, the gate, `bell_offset`, the close ticks and `/api/bells/next`; T-058 the bell, floor, party and salt seeds, the commitment schedule and reveal, the rift record and `rift_cooldown`, and the verifier's seed checks; T-061 `--bell-seed`; T-062 Bell rooms.
- sim: T-048 the Bell config, the private streams, the salt re-seed and `bell.json`; T-049 the floor's labels and starts; T-052 the opening, steps 1 to 4.
- chain: T-067 the `Bell` account, `commit_bell`, `reveal_bell`, and the hooks `commitBell` and `revealBell` (C5).
- client: T-072 the next Bell, the gate and the floor clock.

### C12 amendment of 2026-11-28 (M3): the next floor's seed at the gate

A Bell descent's `start` (C4) and config (C1) carry the seeds of the floors below its entry floor, following `floors.json` `next` while `portal_open` is 1: `"nextSeeds"` in `start` (64 hex each, in floor order; `[]` when the portal is shut) and `"next_seeds"` in the config (an Array of 32-byte PackedByteArray, the seventh Bell key). Each is `child(bell seed, "floor:<n>")`. In M3 a party entering Floor 1 receives Floor 2's seed. At the descent the sim seeds `layout` and `spawns` from it, and `loot`, `crit:<slot>` and `ai` from `child(party seed, "floor:<n>")`, and Noonfall moves to the new floor's `close_tick` (28,800). `resim.gd` derives the seeds from `--bell-seed`; the header is unchanged. In the canonical state they follow M2's Bell keys, each as four signed 64-bit words.

*Choice:* this replaces the stamp planned above ("a deeper floor's seed ... as a stamp when it opens the portal"). The relay cannot tell a true portal claim from a forged one, so a stamp would keep the seed only from honest clients, and every party of the Bell shares the floor seed anyway. A seed in `start` needs no claim, no stamp kind and no wait at the portal.

**Code that must change**

- sim: T-081 `next_seeds`, the floor swap at the descent and `resim.gd`'s derivation.
- net: T-091 `nextSeeds` in `start`, and `next_seeds` in the config `game/net/` builds.

### C12 amendment of 2026-11-28 (M4): the Stele and keyed openings

**The Stele offering.** A party's copy may change its opening once, by an offering laid at the Cartographer's Stele (C1 M4, T-114). Laid before the copy's quake tick and before any mouth has opened, an offering that favours rift F redraws the copy's opening from the same `o = child(floor seed, "rifts")`:

1. Step 1 is skipped: a rift opens in this copy.
2. The eligible rifts are this floor's rifts with `offering` 1 and their bit clear in `rift_cooldown`. F weighs 70 and every other eligible rift 10. With r = u(1) mod W, walking them in ascending `number`, the first whose running total exceeds r opens.
3. and 4. The quake tick and the anchor are the scheduled ones, from u(2) and u(3), whether or not the schedule opened a rift.

The Stele refuses an offering, and the party keeps it, when F's bit is set in `rift_cooldown`, once the copy's quake tick has passed or a mouth has opened, and when the copy has already taken one. A member's own `riftBells` are not the Stele's business: the mouth still refuses a barred party (C9 M2). The Bell's record and `rift_cooldown` never change: the offering changes only this copy, and the result's `stele` and `opening` let the server derive it again (C5 M4).

*Worked example* (Hidden Pieces): the Rimehollow opened last Bell, so its bit is set, and a Shale Wyrm's offering favours the Iron Barrow. Eligible: Sanguine Bastion (3) 10, the Verdigris Shaft (4) 10, the Iron Barrow (5) 70; W = 90. With u(1) = 1,234,567, r = 37; the running totals are 10, 20 and 90, so the Iron Barrow opens, as it would for any r from 20 to 89: 70 in 90.

*Choice (the Stele's weights):* Hidden Pieces' 70 for the favoured rift and 10 for each other wins over Rift Rules' +30 and Noonshards' 3 to 1 tickets. Without an offering the schedule's own weights stand (Sanguine Bastion 0). The offering is tied to the monster that dropped the shard (C7 M4 `stele`), whose region is the one Rift Rules names. Rift Rules, Noonshards and Hidden Pieces now say so.

**Keyed openings.** A lordstone (C16 M4) carried by a living member opens the rift its sheet entry names (C9 M3 `rift`, chosen in the city) when that member holds Interact still for 30 ticks within 24 px of any rift anchor of the lordstone's floor. The rift opens there at once, whatever `rift_cooldown`, the members' `riftBells` and the copy's own opening say, and the lordstone is spent. A run's keyed openings count up from 1 in the order they open, and that number is the `opening` of its claim and warden draws (C13). A riftkey keys an opening only with №23 Riftwright's Key (Rift Loot Rolls), a two-digit relic that waits for band II (M5).

**Code that must change**

- sim: T-114 the redraw and its refusals; T-121 the lordstone's keyed opening.
- net: T-129 the record check of a redrawn opening; T-127 the warden roll of a keyed opening (the relay already keys rolls by opening).

## C13. Stamped events (new 2026-11-28)

Some facts come from the server, not from the players' inputs: the per-tick salt, a warden's rolls, a slot gone silent. The relay stamps each onto an exact tick; the stamp travels in the TICK frame (C4) and is written to the log (C3), so each run still re-runs alone. Owner: net (the relay is the only writer). The simulation applies stamps, the client steps them and the verifier re-runs them.

**A stamp record** is `[kind u8][len u8][payload: len bytes]`, and `len` must be its kind's size.

| Kind | Name | Payload | Stamped | Written to the body | The simulation |
|---|---|---|---|---|---|
| 1 | `salt` | 4: the tick's salt (C12) | on every tick of a salted run | never: the re-run derives it | re-seeds `loot` and `crit` on their first draw in the tick |
| 2 | `warden_roll` | 6: rift number u16 LE, opening u8, then the essence, relic and riftkey draws, u8 each (0 to 99) | on the next tick the relay closes after the first `claim` for that rift and opening | yes | applies it only if that rift's warden is dead in this copy, its rolls are not yet made and the party is still inside; otherwise ignores it |
| 3 | `absent` | 2: slot u8, state u8 (1 absent, 0 back) | on the tick the relay marks a slot absent (90 silent ticks) and on the tick after its first INPUT since | yes | while absent the slot earns no XP and takes no shard share (Parties and Tether rule 11) |
| 4 to 255 | reserved | | for later contracts: a deeper floor's seed (M3), relic supply, linked runs (C22), remains (C24), persistent floors (C25) | | |

An unknown kind or a wrong length is a malformed log (`Nfl` and `nfl.ts` refuse it) or a malformed frame (the client closes the connection).

**The warden draws** come from `w = child(bell seed, "warden:<rift number>:<opening>:<party>")`: the essence draw is u32le(w[0..4]) mod 100, the relic draw u32le(w[4..8]) mod 100 and the riftkey draw u32le(w[8..12]) mod 100 (Rift Loot Rolls). The essence drops below 33, the relic below 33 and the riftkey below 66. `opening` is 0 for the floor's scheduled opening; keyed openings (M4) count up from 1. A sealed pool attempt keeps its rolls on the loot stream and has no claim.

**Rules**

1. **The relay stamps facts, never outcomes.** A stamp holds a derivation from the committed seed or the relay's own observation. The relay never simulates and never checks a claim against the game.
2. **On the next closed tick.** A stamp goes on the first tick the relay closes after it holds the fact, and acts at the start of that tick's step, before anything moves.
3. **The simulation applies only what its own state allows.** A stamp its state refuses changes nothing but `ignoredStamps` and a `stamp_ignored` event. The relay makes one `warden_roll` per rift and opening and ignores later claims, so a forged or early claim can only spend the party's own roll.
4. **Every written stamp is in the input hash** (C3). The salt is neither written nor hashed: it is a function of the committed seed.
5. **Order:** within a tick the salt comes first, then the written stamps in the order the relay made them; `Sim.step` receives them as one byte array in that order.

*Choice:* the salt rides in every frame but is never written. Four incompressible bytes a tick would add 86 kB to each Floor-1 log, which is kept for the life of its characters, and a written salt would still have to be checked against its derivation. The re-run derives it from `--bell-seed`, so the log stays the record of what the players and the relay chose.

*Choice:* `absent` is one of the first kinds, because the haul split (T-055) needs Parties and Tether's absent rule, and that rule is only deterministic if the mark is in the log.

**Code that must change**

- net: T-059 the salt, `warden_roll` from `claim`, `absent` from the relay's mark, stamps in TICK frames and the body, and in `game/net/` the stamps handed to `Sim.step`; T-012's catch-up replays them.
- sim: T-048 `step(inputs, stamps)`, the stamp records in `nfl.gd`, `resim.gd` deriving the salt; T-052 `warden_roll`; T-055 `absent`.
- client: T-076 the warden's rolls revealed from `warden_roll`.

### C13 amendment of 2026-11-28 (M3): the relic pick

| Kind | Name | Payload | Stamped | Written to the body | The simulation |
|---|---|---|---|---|---|
| 4 | `relic_pick` | 6: the pick, u32le(w[12..16]) of the same warden draws, then a mask u16 LE whose bit i means the i-th entry of the rift's `relics` list is capped | on the tick of a `warden_roll` whose relic draw is below 33, right after it | yes | applies it only with that `warden_roll`. The relic is the entry the pick selects modulo the list's total weight (Reckoned Relics rule 9); a capped entry passes the pick to the next uncapped one in list order, or to the list's first four-digit entry when every entry is capped (rule 10) |

The relay derives the pick from the committed seed as it does the warden draws, and takes the mask from the registry's weekly mint counts (C16). Four-digit relics are never capped and every M3 list holds only four-digit relics, so the mask is 0 in M3. `resim.gd` checks the pick against its derivation (`{"error"}` on a mismatch); the mask is the relay's observation and stands as written. A `warden_roll` that drops a relic with no `relic_pick` gives the list's first entry. A sealed pool attempt has no stamp: it picks from the loot stream and ignores supply. Kinds 5 to 255 stay reserved.

**Code that must change**

- sim: T-085 applies `relic_pick`, and `resim.gd` checks it.
- net: T-093 the relay stamps it, with the pick from the warden derivation and the mask from the registry.

### C13 amendment of 2026-11-28 (M4): the lord's waking, its writ, and the chief's roll

| Kind | Name | Payload | Stamped | Written to the body | The simulation |
|---|---|---|---|---|---|
| 5 | `lord_wake` | 2: lord number u8 (`lords.json`), then writ u8 (1 when the party holds a writ for this lord this Bell, else 0) | on the run's first tick, for each lord of the entry floor and of every floor in `next_seeds` that wakes this Bell, in lord-number order, after the salt | yes | puts the lord in its place in this copy (Morrowgrim's checks, Old Hollowmaw's shelf); with writ 0 its regalia and lordstone drop `seized` (C11 M4). A lord with no stamp sleeps in this copy |

- **The schedule bounds the relay.** `resim.gd` refuses (exit 1) a `lord_wake` for a lord whose `lords.json` schedule does not wake it in the header's Bell (b mod `interval` ≠ `phase`), so the server can never wake a lord off schedule. It may keep one asleep for a whole Bell (a switch per lord, for a fault found live), and then no party of that Bell gets its stamp.
- **Every party of a Bell gets the same wakings;** the writ byte is the party's own (C15 M4). After the reveal anyone can compare the stamps of a Bell's logs.
- **The chief's roll.** A hidden boss (the war camp's chief, C7 M4) is rolled like a warden: its `chief` claim (C4 M4) gets one `warden_roll` per floor per run, with rift field 32,768 + the floor number (never a rift's number) and opening 0, drawn from `w = child(bell seed, "chief:<floor>:<party>")`. The essence drops below 33 and the relic below 33 (66 each for the Overlord); the third draw is unused, since a chief drops no riftkey. A `relic_pick` follows as for a warden, over the camp's `relics`. A sealed run never has a chief.

*Choice:* the writ rides in the waking stamp. The sim never reads a writ to decide a fight, but a poached lord's trophies are seized (Floor Lords), and with the writ in the log the seizure is part of the verified result rather than a server decision taken on trust.

*Choice:* waking by stamp, not by the sim reading the schedule alone, gives the server one safe lever, keeping a lord asleep, with no content change; the schedule check in the re-run stops the lever from ever waking one.

Kinds 6 to 255 stay reserved.

**Code that must change**

- net: T-127 `lord_wake` with the room's writ bytes, the switch per lord, and the `chief` claim's roll and pick.
- sim: T-121 applies `lord_wake` and `resim.gd` checks it; T-120 applies the chief's roll and `resim.gd` checks its derivation.
- client: T-136 the waking and the writ.

## C14. Shard ledger (new 2026-11-28)

Noonshards are one off-chain currency (canon section 11, and option (a) of the shard question in the roadmap). This contract fixes where balances live, the only names an entry may carry, idempotency and the weekly report. Owner: net (`server/src/city/ledger.ts`, with its tables in `server/src/city/migrations/`). Every city service writes through it (C15, C17, C18, C19); the client reads it; the chain never does.

**Balances.** One per character, keyed by its asset, in whole shards, never negative, and always the sum of the character's entries. A character's banked shards are its vault's (C19): the city has no other purse.

**An entry**

| Field | Meaning |
|---|---|
| `id` | Serial, ascending |
| `asset` | The character |
| `delta` | Signed shards, never 0: + a credit, − a debit |
| `class` | `faucet` (creates shards), `sink` (destroys them), `transfer` (moves them between two balances; its legs sum to 0) or `reversal` (undoes one debit exactly) |
| `name` | One of the fixed names below |
| `key` | The idempotency key, unique |
| `ref` | What it belongs to: a run id, listing id, request id, dead character, or for a `reversal` the debit's id |
| `bell` | The Bell id current when it was written |
| `earned` | The part of `delta` that is earned; the rest is marked |
| `ts` | Unix seconds |

**The fixed names.** Guard G4 (`test_ledger_sources`): the module refuses any other name, and there is none called `purchase`.

| Class | Names |
|---|---|
| faucet | `drop` (noonshards carried out and banked at Noonfall: a living delver's C11 `shards`), `assay` (the Assay House buying a good or burning an asset it bought), `bounty` (a finder's 2% for a Return), `quest` (Guild requests, M6) |
| transfer | `sale` (a market sale: the buyer −, the seller +), `inheritance` (a vault passing: the dead −, the heir's character +) |
| reversal | `reversal` (a debit whose service failed) |
| sink | `board`, `goods` (stalls, smithies and the Assay House's stock, at list), `tether`, `repair`, `mend`, `deletion`, `cure`, `appraisal`, `search`, `vault_slots`, `heirloom_seal`, `market_fee`, `salvage_duty`, `redeem_fee`, `death_duty`, `tithe` |

**Earned and marked.** Every balance holds `earned` and `marked`. Marked shards come only from the wallet rail, which stays off until the owner decides (ROADMAP owner decision 12), so in M3 every shard is earned and `marked` is 0. The rules are fixed now, so that nothing has to move later: a debit spends marked shards first, a transfer carries its mix to the receiver, and only earned shards pay the Tithe (C18, G7).

**Rules**

1. **Idempotent.** A write whose `key` exists changes nothing and returns the first result. The keys: `drop:<runId>:<asset>` and `board:<runId>:<asset>` (T-063's `drop` entries keep theirs); `tithe:<asset>:<year>`; `sale:<listingId>:<buyer|seller|fee>`; `death:<asset>:<step>`; and `req:<asset>:<request>` for every client action, whose body carries `"request": "<uuid v4>"` (C15).
2. **Atomic.** A service's entries commit in one database transaction with its change to the city's tables (pack, vault, listing, registry), or none of them does.
3. **Never negative.** A debit that would take a balance below 0 is refused (409 `short`, with `need`), except `board`, which takes what is there and forgives the rest (Currency and Prices rule 3).
4. **Verified runs only.** `drop` is written only from the result of a `verified` or `rejected` run, never from practice or a `void` run (as T-063).
5. **Debit before the chain.** A service that also writes the chain (a deletion, a cure, an asset sale) debits first and calls the chain through the durable queue. A definitive failure writes the `reversal`; a crash resumes the queue (as in T-040).
6. **Locked and dead.** A character in a descent can be credited by its own settlement but not debited by a service (409 `in_descent`). A dead character's balance moves only by its death settlement (C19).

**The weekly report.** Week w is Bells 336 × w to 336 × w + 335. `GET /api/economy/week/:w` is public:

```json
{ "week": 2939, "fromBell": 987504, "toBell": 987839, "stock": 552000000, "active": 1000,
  "faucets": {"drop": 702500000, "assay": 42000000, "bounty": 1000000, "quest": 0},
  "sinks": {"board": 4400000, "tithe": 79000000, "...": 0}, "transfers": {"sale": 180000000, "inheritance": 6500000},
  "reversals": 1200, "stockPerActive": 552000, "change4w": 160, "lever": null }
```

`stock` is the sum of every balance when the week closed; `active` the characters that entered a Bell in it; `change4w` the change in `stockPerActive` over four weeks, in hundredths of a percent; `lever` the next lever of Sinks and Faucets once `change4w` passes +200 (or the last one pulled, to ease, below −200), else null. Pulling it is the lead's call, announced through `prices.ts` (C15). `GET /api/economy/week` is the last closed week.

**The balance route** `GET /api/characters/:asset/shards` (C5 M2) gains `"earned"` and `"marked"`, and each entry gains `"id"`, `"class"`, `"name"`, `"ref"` and `"bell"`; `source` stays as an alias of `name`. Paged with `?before=<id>&limit=50`.

**Code that must change**

- net: T-088 the ledger and its tables, the names and keys, G4's `test_ledger_sources` and G7's `test_tithe_sources`, the property test (balances equal the sum of entries under random traffic, and a replayed request writes once), the report and the route, with T-063's `drop` entries carried over.
- client: T-102 the balance on the character card. (The chain reads no balance.)

### C14 amendment of 2026-11-28 (M4): the new sinks

| Class | Names added |
|---|---|
| sink | `writ` (a lord's writ, C15 M4), `marks` (the mark-house), `pact` (the pact rite), `feed` (a beast's feeding: the noonshards it eats), `words` (the brood-house), `mark_lift` (the temple lifting a lasting mark) |

Keys: `writ:<bell>:<lord>:<room code>:<asset>` for each member's share; the halls and the lift use `req:<asset>:<request>`. An offering laid on the Stele is a good spent in the Hollow and writes no entry. No faucet is added: an offering sold to the Assay House is `assay`, and seized trophies never reach the ledger.

**Code that must change**

- net: T-127 `writ`; T-128 `marks`, `pact`, `feed`, `words` and `mark_lift`; G4's `test_ledger_sources` lists them.

## C15. City services (new 2026-11-28)

Between Bells a character lives in Dunmarrow. Every city action is one server transaction outside the simulation, written through the ledger (C14). None happens during a descent, and none changes a result. This contract fixes the character's city state, every route with its body and refusals, the loadout that becomes the next sheet, and where each price lives. Owner: net (`server/src/city/`). The client calls it, and the chain reads the loadout (C9, C16).

**Where things are.** A character's goods (C16: everything that is neither an item asset nor the bound kit) are in its **pack**, which it carries into its next descent, or in its **vault** (C19). Its item assets are its wallet's (C16) and may be worn or carried. The bound kit is always its own and takes no space. Purchases go into the pack (or the vault, if asked), and what a living delver carries out (C11 `goods` and its pieces) comes back into the pack.

**Common rules.** Every POST needs the session (C5) of the wallet that owns the character, a living character not in a descent unless a route says otherwise, and `"request": "<uuid v4>"`, its ledger key (C14). A success returns the city state below. A refusal returns `{"error": "<code>", ...}`:

| Status | `error` | When |
|---|---|---|
| 401 | `session` | No valid session |
| 403 | `not_owner` | The session's wallet does not own the character |
| 404 | `unknown` | An id, piece, listing or record that does not exist |
| 409 | `dead`, `in_descent` | The character's state |
| 409 | `short` (with `need`) | The balance (C14) |
| 409 | `carry` (with `limit`) | Over an item's carry limit or a shared limit |
| 409 | `vault_full` (with `slots`) | No vault slot for it |
| 409 | `audit` (with `code`, such as `ERR_GEAR`) | The loadout fails `Budget.audit` |
| 409 | `held` | An item asset that is listed, owed, frozen, at the Guild or sealed as the heirloom |
| 409 | `bound` | The kit, which is never sold, listed or banked |
| 409 | `not_sold` | The city does not sell or buy it, or will not do this to it |
| 409 | `confirm` | A typed name or a second confirmation is missing |
| 502 | `chain` | The chain write failed and the debit was reversed |

**The city state** `GET /api/characters/:asset/city`:

```json
{ "asset": "<base58>", "balance": 4210, "earned": 4210, "marked": 0,
  "worn": {"weapon": {"id": "axe_shield"}, "body": {"ref": "g:18"}, "trinket1": {"asset": "<base58>"}},
  "pack": [{"id": "torch", "count": 2}, {"id": "small_draught", "count": 2}, {"ref": "g:31"}],
  "buttons": {"1": "small_draught", "2": "ration"},
  "vault": {"slots": 30, "goods": [{"id": "ration", "count": 4}, {"ref": "g:40"}]},
  "pieces": {"g:18": {"id": "body", "pattern": "mail", "tier": 1, "wear": 280, "repairs": 0}},
  "heir": "<wallet>", "heirloom": null, "finds": [], "inheritance": [], "tithe": {"...": "C18"}, "board": 400 }
```

A good piece is a registry `ref` (`g:<n>`, C16), a stack is an `id` and `count`, and an asset is its address.

**Routes** (paths are under `/api/characters/:asset/` unless whole)

| Method and path | Body | Does | Task |
|---|---|---|---|
| `GET /api/city/prices` | | `{"goods": {"torch": {"price": 300, "where": "stall"}}, "services": {"board": 400}, "next": [{"name", "price", "fromBell"}]}` | T-089 |
| `GET city` | | The city state | T-089 |
| `PUT loadout` | `{"worn": {slot: {"id"} or {"ref"} or {"asset"}}, "pack": [{"id", "count"} or {"ref"} or {"asset"}], "buttons": {"1": id, "2": id}}` | Sets the next descent: what is worn and carried. Every other good it holds goes to the vault (`vault_full`). Checks carry limits and the audit (`carry`, `audit`); an asset must be the wallet's and free (`held`) | T-089 |
| `POST buy` | `{"id", "count", "pattern", "tier", "to": "pack" or "vault"}` | At list from a stall (consumables, tools, the empty phial) or a smithy (tier-1 and tier-2 pieces), into the pack or the vault (`carry`, `vault_full`, `not_sold`); sink `goods` | T-089 |
| `GET /api/city/assay` | | The Assay House's stock, `[{"ref" or "id", "count", "price"}]` | T-089 |
| `POST buy` | `{"from": "assay", "ref" or "id", "count"}` | From that stock, at list; sink `goods` | T-089 |
| `POST sell` | `{"id", "count"}`, `{"ref"}` or `{"asset"}` | The Assay House pays assay: half list; a material its grade's shard; a riftkey twice its warden's grade's shard; a relic its `assay`. Faucet `assay`. Never a one-digit relic, a filled phial, the kit or a sealed heirloom (`not_sold`, `bound`, `held`). An asset returns `{"transaction"}` (`burn_item`, C16) for the owner to sign, and the credit lands when it confirms | T-089 |
| `POST appraise` | `{"asset"}` or `{"ref"}` | 3,000: reads a secret relic's № and certifies wear and repairs (`appraised` in the item view); sink `appraisal` | T-089 |
| `POST search` | `{"id"}` | 30: that kind's last 20 sales and the listing board's lowest asks (C17); sink `search` | T-089 |
| `POST repair` | `{"ref"}` or `{"asset"}` | At a forge: missing × list ÷ (2 × maximum), rounded up, × the modifier; a relic is mended at the Assay House with assay in place of list (`mend`); at most 3 repairs (`not_sold` after the third); sink `repair` or `mend` | T-093 |
| `POST salvage` | `{"ref"}` or `{"asset"}` | One material of the tier's grade per two units of its slot, at least one, into the pack; an asset returns `{"transaction"}` (`burn_item`) | T-093 |
| `POST vault/slots` | | 10 more slots, to 60, for 20,000 × the modifier; sink `vault_slots` | T-090 |
| `POST heirloom` | `{"ref"}`, `{"asset"}` or `{}` | Seals one heirloom for 1,000 × the modifier (sink `heirloom_seal`), replacing any other; `{}` unseals it, free | T-090 |
| `POST finds/:id` | `{"keep": true}` | The finder's choice for a piece held at the Guild (C19) | T-090 |
| `GET inheritance`, `POST inheritance/redeem` | `{"from": "<dead asset>"}` or `{"item": id}` | C19 | T-090 |
| `POST temple/delete` | `{"slot", "name", "again"}` | 50,000 × 2^deletions × the modifier. `name` is the essence's name as typed (`confirm`); a warden essence of printed grade 5 or better also needs `"again": true` (`confirm`); a floor-lord essence is refused (`not_sold`). Debit, then `deleteEssence` (C5); sink `deletion` | T-091 |
| `POST temple/cure` | `{"stacks"}` | 300 × stacks × the modifier, then `cureCurses`. The screen offers stacks − 14, the fewest that end the persistence (C10 M2); sink `cure` | T-091 |
| `GET guild/grade` | | `{"soul": 8, "guild": 8, "passed": 9, "essences": [{"id", "grade"}]}`. Soul grade = (2 × sum + n) ÷ (2n) over the printed grades, a floor-lord essence counting 1, and 9 with none (Guild and Delver Grades) | T-091 |
| `POST /api/rooms/:code/tether` | `{"request"}`, with the leader's session | The Tether for the room's Bell: 1,500 ÷ n from each of the n members, the leader paying any remainder; sink `tether`. Refused for a solo room, a started room or one already Tethered, and when a member is short (`short`, with `slot`). The room's `tether` becomes true (C4) | T-091 |
| `GET tithe`, `POST tithe/pay`, `POST tithe/defer` | | C18 | T-092 |
| The market's routes | | C17 | T-094 |

**Modifiers.** Services (board, repairs, mends, deletion, cures, appraisal, search, vault slots, the seal) cost Barbarians 125%, and board costs Dragonkin 200% (Currency and Prices rule 4); price × modifier ÷ 100 is rounded up. Goods are never marked up, and the Tether is a good. Renown's Trusted, Storied and Shunned arrive with C23 (M6).

**At the verdict** (`settleRun`, after the ledger's `drop`): each living delver pays `board` (400 × its modifier); its carried-out goods and pieces return to its pack with their new wear (C11); its tier-1 finds join the pack as goods; finds that mint are rows `owed` until their mint confirms (C16). Then come the Tithe (C18) and each death (C19).

**Where prices live.** Goods' list prices are `items.json` `price` and the tier prices of `bands.json` (C7), content shipped with the build. The canon's prices (torch 300, ration 100, small draught 800, essence phial 150,000, Tether 1,500, the first deletion 50,000, the Tithe, the 5% fee) never move. Service prices and the levers of Sinks and Faucets live in `server/src/city/prices.ts`, each with the Bell from which it applies, and a change is announced 336 Bells (a week) ahead in `/api/city/prices` `next`.

**The loadout becomes the sheet.** `loadoutOf(asset)` (the C5 seam) returns the C9 `items` built from `worn`, `pack` and `buttons`, with the registry's wear, and for a pool attempt the worn pieces and relics with the rift's `issue`. The sheet is read at the lock (C4), so a loadout change is refused while the character is in a descent.

*Choice:* there is no third place. A good is worn, in the pack or in the vault, and `PUT loadout` moves goods between pack and vault by saying what the pack holds. A good carried into the Hollow is at risk; a banked one is not.

*Choice:* the Assay House resells goods only. An item asset it buys is burnt, its rent returned to the seller's purse, because the house never sells an item (canon section 11, Never Sold).

*Choice:* the listing board is free to browse (C17), and the Assay House's 30-shard search sells a kind's sale history and lowest asks. A paid read of the whole board would make every glance at the market a debit.

*Choice:* the server checks a loadout with a TypeScript port of `Budget.audit` (`server/src/city/audit.ts`), tested on `docs/vectors/audit.json`. `Sim.create` refuses anyway, so a bug in the port costs a refused start, never a wrong result.

**Code that must change**

- net: T-089 the city state, `loadout` and `loadoutOf`, the stalls and smithies, the Assay House (buying, selling, appraisal, search, its stock), `prices.ts`, board at the verdict and the audit's port; T-090 vault slots, the heirloom, finds and inheritance; T-091 the temple, the grade card and the Tether; T-093 repairs and salvage.
- sim: T-084 `docs/vectors/audit.json`.
- client: T-102 the ward pages and the character card; T-103 the stalls, the Assay House, the loadout and the two buttons; T-104 equipment, the audit preview (`Budget.audit` read from the sim, never written) and repair at the forge; T-105 the temple, the grade card and the Tether.
- chain: T-096 `sheetOf` reads `loadoutOf`.

### C15 amendment of 2026-11-28 (M4): writs, the race halls, the Last Gift, the lift and the Stele's goods

**Refusals** beyond C15's, all 409: `race` (not this race's route), `level` (with `need`), `bells` (with `bellsLeft`), `raw` (the newest mark is still raw, with `left`), `uncalled`, `taken`, `no_pact`, `known`, `complete`, `bloodline` (the `Bloodline` is missing: open it first, C5 M4), `not_awake`, `filed`, `tithe`, `lord`, `gifted`.

**Routes** (paths are under `/api/characters/:asset/` unless whole)

| Method and path | Body | Does | Task |
|---|---|---|---|
| `GET /api/lords` | | `[{"lord", "name", "floor", "grade", "interval", "phase", "awake": true, "asleep": false, "next": [<three bell ids>], "writ": 3000}]`: the Guild's posted schedule; `asleep` when the server holds the lord asleep this Bell | T-127 |
| `POST /api/rooms/:code/writ` | `{"lord", "request"}`, with the leader's session | A writ for the room's Bell: the lord's writ price ÷ n from each of the n members, the leader paying any remainder; sink `writ`; no refund. Refused when the lord does not wake on that Bell or is held asleep (`not_awake`), for an untethered party of two or more (`tether`), a started room (`started`), a writ already filed (`filed`) and a short member (`short`, with `slot`). The lobby's `writs` gains it (C4 M4) | T-127 |
| `GET race` | | `{"hall": "mark-house" \| "pact-ring" \| "brood-house" \| null, "blood": {C20}, "next": {"step", "price", "needs": {"level", "bells", "raw"}} \| null}` | T-128 |
| `POST race/mark` | `{"branch"}` (at stage 3 only) | A Barbarian's next mark stage at 15,000, 30,000, 60,000, 120,000, 240,000 or 480,000; sink `marks`; then `writeBloodline(1, branch)`. Refused `race`, `raw`, `complete`, `bloodline` | T-128 |
| `POST race/pact` | | A Called Beastfolk's pact rite at level 2 or more, 5,000; sink `pact`; then `writeBloodline(2)`. Refused `race`, `uncalled`, `level`, `taken`, `bloodline` | T-128 |
| `POST race/feed` | | The beast's next stage at 10,000, 40,000, 150,000 or 500,000, 3 entered Bells after the last; sink `feed`; then `writeBloodline(3)`. Refused `race`, `no_pact`, `bells`, `complete` | T-128 |
| `POST race/word` | `{"word": "stay" \| "fall" \| "burn" \| "mend"}` | A Dragonkin's next Word at 20,000, 60,000, 150,000 or 400,000 by its place in the order learned, at level 3, 5, 7 or 9; sink `words`; then `writeBloodline(4, word)`. Refused `race`, `level`, `known`, `complete`, `bloodline` | T-128 |
| `POST race/gift` | `{"slot", "name", "again": true}` | The Last Gift (C20): a Barbarian of level 4 or more, with a Tithe year settled and none deferred, giving an essence that is neither a floor lord's nor itself a gift. `name` is the character's own name as typed and `again` the second confirmation (`confirm`). Returns `{"transaction"}` of `last_gift` (C5 M4) for the owner to sign; once it confirms, `onCharacterDied` settles the estate. Refused `race`, `level`, `tithe`, `lord`, `gifted` | T-128 |
| `POST temple/lift` | `{"mark": "forsworn"}` | Lifts a lasting mark at its `marks.json` `lift` × the modifier; sink `mark_lift`; then `liftMark`. `unknown` when it is not held | T-128 |
| `GET /api/rifts/:id/practice` | | `{"rift", "week", "seed"}`: the rift's public practice seed this week, SHA-256 of `"noonfall-practice:<rift number>:<week>"` in ASCII, the week being floor(bell ÷ 336), for every rift whose `kind` is `sealed` | T-129 |
| `POST /api/rooms` | `{"rift", "character", "ladder": true}` | A free-ladder room: a real descent of a sealed rift (locked, recorded, deaths stand) on a fresh per-attempt seed (T-013's), with no stake | T-129 |
| `GET /api/ladder/:rift` | `?band=1&week=` | `{"rift", "band", "week", "clears": [{"party", "clearTick", "deaths", "runId"}]}`, fewest ticks first. A character's verified ladder clears count for C26's entry gate (M9) | T-129 |

**Prices.** Writs, the halls and the lift live in `server/src/city/prices.ts`, each with the Bell from which it applies, defaulting to the figures above (`lords.json` and the race notes). They are shard sinks the owner accepts (ROADMAP 9). *Choice:* the writ is a party's good, like the Tether, with no race modifier, and the halls sell their race's own rites at their notes' prices with none; the lift is a temple service and takes the Barbarian's 125%.

**The Stele's goods.** An offering is a good: it comes back in `goods`, banks in the vault, is carried by `PUT loadout`, lists as a stack of up to 20 and sells to the Assay House for its grade's shard, 100. Regalia and lordstones are assets, and the Assay House does not buy them (`not_sold`) until the owner prices them.

**At the verdict** (`settleRun`): a seized trophy writes a registry row `seized` and nothing else; the world's first writ kill of a lord sends `recordLordFirst` (C5 M4).

**Code that must change**

- net: T-127 `/api/lords`, the writ route and the room's `writs`, seized trophies and `recordLordFirst`; T-128 the halls, the gift desk and the lift; T-129 the offering goods, practice seeds and the ladder.
- client: T-136 the schedule and the writ; T-137 the halls and the gift desk; T-135 the lift and the offerings.
- chain: T-130 the bloodline transactions the halls need first.

## C16. Item assets (new 2026-11-28)

C10's item design, made a contract: what becomes an asset, its identity and address, the one collection, the purse, the freeze at `begin_descent`, the settlement in `record_descent`, owed finds, and the off-chain registry of wear and repairs. Owner: chain (the program and its hooks). The sim reports items (C11), the net lane keeps the registry and decides each settlement, and the client shows them.

**Milestone 1: CR-009, accepted.** Built behind `core-asset`: `create_item_collection` makes the collection at `["items"]`. `record_descent` mints the Rimeseal Ring (№9311) carried out by a living holder, at `["item", character asset, descents, place]`, paid from the holder's purse `["purse", owner]`, with the Permanent Freeze (unfrozen), Burn and Transfer Delegates held by `Config`, Royalties of 500 bp to `Config.treasury`, and Attributes. A record whose purse cannot pay is written all the same and the item is announced owed (`ItemOwed`). Its errors and events stand (C6). M3 generalises it as follows and keeps its choice: **an item the purse cannot pay for is owed and minted only by a later `record_descent`, never by another instruction.**

**What is an asset**

| Thing | Is | Why |
|---|---|---|
| Equipment of tiers 2 to 5 found in the Hollow | an asset | Item Assets rule 1 |
| Relics, riftkeys, filled phials | an asset | Item Assets rule 1 |
| Tier-1 pieces, found or bought | a good | sold to the city, worn or banked; never minted |
| City-made pieces of any tier (smithies, the Makers' Hall) | a good | the first choice below |
| Empty phials, consumables, tools, materials | a good | |
| The class weapon, plain clothes, the starting torch and rations | bound | never sold, listed, banked, dropped or inherited |

*Choice (city-forged tier-2 pieces):* a piece bought ready-made or forged in the city is a good, never an asset and never listed. Only `record_descent` mints, and only finds (G9), and the house never sells an item. Upgrading an asset by a tier (M5) updates its attributes and mints nothing. Equipment Tiers rule 10 is to say so.

*Choice:* only a filled phial is an asset. An empty phial is sold by a stall, so as an asset it would be a minted item the house made for sale (Never Sold); it becomes an asset when it is carried out filled. Item Assets rule 1 is to say so.

*Choice (items are Core assets):* Market and Fees' database model ("objects stay in the database", with lazy settlement on the wallet rail) is superseded. Items are Core assets with permanent delegates held by `Config` (C10); the in-game market moves them through the program (C17), and only goods move in the database. Market and Fees is to say so.

**Identity.** On chain an item is an `ItemRef {kind, number, pattern, tier}` (C6), checked by kind (`InvalidItem`):

| kind | What | number | pattern | tier |
|---|---|---|---|---|
| 1 | equipment | its `items.json` entry's `number`, 1 to 4,095 | its pattern's `number`, 1 to 15 | 2 to 5 |
| 2 | relic | the catalogue № (`relics.json`), 1 to 9,999 | 0 | its number's digits: 4, 3, 2 or 1 |
| 3 | riftkey | its rift's `number`, 1 to 255 | 0 | 0 |
| 4 | filled phial | the essence's `number`, above 0 | the orb's colour, 1 to 13 (C10) | 0 |

**The asset** (CR-009's, generalised). A Metaplex Core asset at `["item", character asset, descents u16 LE, place u8]` (C10); a retried record meets the existing account and cannot mint twice. Owner: the holder's wallet. In the items collection, whose update authority is `Config`. Name: the one the authority passes (for example "Mail body II", "№9311 Rimeseal Ring", "Phial of Goblin (green)", "Riftkey of the Rimehollow"). `uri` = `ITEM_METADATA_BASE` + address + `/metadata.json` (C5). Plugins, all fixed at the mint and all held by `Config`: Permanent Freeze Delegate (`frozen: false`), Permanent Burn Delegate, Permanent Transfer Delegate, Royalties (500 bp to `Config.treasury`, rule set none until the owner names an allowlist, ROADMAP 16), and Attributes (`kind`, `number`, `pattern`, `tier`, `wear` 0, `character`, `descent`).

*Choice:* wear is not kept in the attributes. It changes on every descent, and writing it there would add a CPI per item per record. The `wear` attribute stays CR-009's 0 at the mint; the registry holds the live wear and the metadata serves it (C5).

**The purse.** A system account with no data at `["purse", wallet]`. Anyone may fund it with a plain transfer; only its wallet withdraws it (`withdraw_purse`). A mint needs the rent of `ITEM_ASSET_MAX_BYTES`, plus `CORE_FEE` and `PURSE_MIN`: 7,736,160 lamports at today's rent. It spends the asset's true rent and Core's fee: 6,406,800 for the Rimeseal Ring's 577 bytes, so 0.05 SOL pays about seven such mints, not the fifteen in Item Assets. A burn returns the asset's rent to the purse of the wallet that owned it (T-096 confirms where Core sends it and moves it there in the same instruction); Core's fee is not returned. T-101 measures every kind and the client suggests a purse from the figures. Who pays is the owner's decision (ROADMAP 5): the notes' purse is built, and the house paying instead would change only the payer account.

**Owed finds.** A find whose holder's purse cannot pay, or that the server holds back (a flagged descent, C26 in M9), is announced `ItemOwed` and kept by the registry as `owed`, at the address of the record that found it. It is minted by a later `record_descent` of any character of the same wallet, as action 6, once the purse can pay (C6). Until then it cannot be worn, carried or listed. A wallet that never descends again keeps it owed.

**The life of an asset**

| State | Entered by | Then |
|---|---|---|
| owed | a find the purse could not pay for, or held back | minted by a later record of its wallet |
| free | a mint, a thaw, a release, a sale | its owner may trade it anywhere (royalty 500 bp); the program does not move it |
| carried | `begin_descent` (frozen) | `record_descent`: thawed, burnt or sent to the Guild; `abandon_descent`: thawed |
| listed | `list_item` (frozen, with a `Listing`) | `settle_sale` (to the buyer, thawed) or `delist` (thawed) |
| at the Guild | `record_descent` action guild: owned by `Config`, frozen | `release_item` to the finder or the heir (C19), or `burn_item` as a forfeit |
| burnt | `record_descent` (lost, or its final break), `burn_item` (salvage, a sale to the Assay House, a forfeit) | nothing. Its registry row stays as history, and a relic's № returns to the Reckoning |

**Minting** happens only in `record_descent` (G9: a check on `programs/` fails the build otherwise). Every mint can be audited against the run's public result (C5 `GET /api/runs/:id`): its finds, their holders and the record's signature.

**Settlement** is C11's table, turned into each delver's `ItemOut` list by `settleRun` (T-093) and written by `onRunVerified` (T-096): the carried assets first (thaw, guild or burn), then the finds (mint or owe), then the wallet's owed finds its purse can now pay. A final break (wear 0 with its three repairs spent) burns an asset its owner carried out. A void run thaws everything.

**Pools.** A pool attempt admits equipment up to the band's tier and at most the band's number of relics, none of a better tier, checked by `begin_descent` from the attributes (C6). The relic allowance and the gear score are the audit's (C9), and the consumables are the rift's `issue`.

**The registry** (off chain; net, `server/src/city/registry.ts`, T-093) has one row per item asset (keyed by its address, owed ones included) and per good piece (keyed `g:<n>`):

| Field | Meaning |
|---|---|
| `key` | The asset address, or `g:<n>` |
| `kind`, `id`, `pattern`, `tier`, `number` | What it is |
| `wear`, `durability`, `repairs` | Points or uses left; its maximum (`bands.json` `gear`, or the relic's `life` or `uses`); repairs used, 0 to 3 |
| `state` | `owed`, `free`, `carried`, `listed`, `guild`, `burnt` for an asset; `pack`, `vault`, `guild`, `lost` for a good |
| `character` | The character whose pack, vault or loadout holds it; for an asset, also its owner's wallet |
| `heirloom`, `appraised` | Flags |
| `origin` | `{character, descent, place, runId, bell}` |
| `signatures` | Its mint, every settlement, sale and burn |

Wear changes only through a verified result (C11 `wear`), a repair (C15) or a rewind the simulation reports, and each change is a history entry, so the wear in any sheet can be traced to runs and repairs. Relic supply: the registry counts mints per relic № per week (336 Bells) and gives the relay the mask of C13's `relic_pick`.

**Code that must change**

- chain: T-095 CR-009's mint generalised to every kind (`ItemRef`, names passed in, owe and the owed mints) and the purse; T-096 the freeze, the settlement, the pool check, Guild custody, `release_item` and `burn_item`; T-100 the item view and its metadata; T-101 rent and compute measured, and the purse to suggest.
- net: T-093 the registry, `settleRun`'s item actions, repairs, salvage, owed finds and the relic counts; T-089 the burn of an asset sold to the Assay House.
- sim: T-085, T-086 and T-087 report every piece as C11 says.
- client: T-104 wear, fade and repairs; T-106 the wallet's assets, its owed finds and the purse.

### C16 amendment of 2026-11-28 (M4): regalia and lordstones

| kind | What | number | pattern | tier |
|---|---|---|---|---|
| 5 | regalia | its lord's `lords.json` `number`, 1 to 255 | 0 | 0 |
| 6 | lordstone | its floor's number, 1 to 10 | 0 | 0 |

- **Names** are passed by the authority, for example "Grimlight, regalia of Morrowgrim" and "Lordstone of the Lantern Caves"; the attributes are M3's with `kind` 5 or 6.
- **Mints** happen only in `record_descent`, from a writ kill (C11 M4). A seized trophy never mints, so G9 is unchanged.
- **Wear.** A regalia wears like a relic, by its `life` in `lords.json`. A lordstone never wears; it is spent by its one use, and `record_descent` burns it.
- **Worn.** A regalia takes a `trinket` slot and counts as one relic worn against the band's `relics.worn`, its `audit` against the allowance (C9 M3), so a character wears one (Floor Lords).
- **Pools** admit neither (C6 M4, `ItemAboveBand`). *Choice:* until the Margin Rule measures regalia, a lord's trophy stays out of every staked event, as lords themselves do (Rift Passes).
- **The registry** (T-093) gains the state `seized` for a trophy taken at the gate.

**Code that must change**

- chain: T-134 kinds 5 and 6, their names and attributes, the burn of a spent lordstone and the pool refusal.
- net: T-127 the registry's new kinds and its `seized` rows.
- sim: T-121 the trophies as finds with `seized`, and the spent lordstone.
- client: T-136 the trophies in the wallet's items and after a run.

## C17. Market (new 2026-11-28)

Player trade in Dunmarrow, for shards only: the program, not trust, moves an item asset, and the ledger moves the shards. Owner: net (`server/src/city/market.ts`). The chain settles (C6, T-097) and the client trades. The wallet rail (USDC between wallets) stays out until the owner decides (ROADMAP 12). Outside the game an unlisted asset trades on any Core marketplace with its royalty, and the program never interferes.

**A listing** is one item asset, or a stack of up to 20 of one consumable or material, at a whole-shard price of at least 1, for 336 Bells. Good pieces (tier-1 and city-made) are not listed: their outlet is the Assay House (C16). Never listed: the bound kit, a sealed heirloom, an owed or held asset, and a one-digit relic (for the Blind Auction, later). A listed asset is frozen by `list_item`; listed goods leave the seller's pack or vault. Neither can be worn or carried.

**Routes**

| Method and path | Body | Response | Task |
|---|---|---|---|
| `GET /api/market` | `?id=&kind=&tier=&after=<cursor>` | `{"listings": [{"listing": "<16 hex>", "seller": "<character asset>", "item": {the item view} or {"id", "count"}, "price", "fee", "listedBell", "expiresBell"}], "next"}`, cheapest first, then oldest | T-094 |
| `POST /api/characters/:asset/market` | `{"asset", "price"}` or `{"id", "count", "price"}`, with `request` | For goods: `{"listing"}`, open at once. For an asset: `{"listing", "transaction"}`, `list_item` for the owner to sign (C5 `listItemTx`); the listing opens when `ItemListed` is seen | T-094 |
| `POST /api/market/:listing/buy` | `{"character": "<asset>", "request"}` | Goods: done at once. An asset: 202 `{"state": "settling"}`, and the listing reads `"sold"` once it settles | T-094 |
| `DELETE /api/market/:listing` | `{"request"}` | The seller withdraws: goods return to its vault; an asset is delisted by the authority | T-094 |
| `GET /api/characters/:asset/market` | | Its open listings, its sales, and the trade gate's state `{"ageDays", "bells", "listingsThisWeek", "open"}` | T-094 |

Refusals beyond C15's: 409 `gate` (with the condition that fails), `own_listing`, `closed`, `stack` (over 20).

**The fee** = price × rate ÷ 100, rounded down and at least 1: rate 5, or 10 for a Dragonkin seller (holders of Wyrm's Favour later). The seller pays it from the proceeds and it is destroyed (`market_fee`); the seller banks price − fee as a `sale`. Worked: a relic sold at 40,000 pays 2,000 and banks 38,000.

**The trade gate** binds sellers on this rail. The seller's wallet has held a character for 14 days (its first character's `rolled_ts`), its characters have entered 24 Bells between them, and it has opened at most 10 listings in the last 336 Bells. Buying is not gated, and a sale to the Assay House is not a listing. *Choice:* the gate binds the in-game rail only, as Market and Fees has it, because otherwise a farm could cash its haul out for shards; Trade Fee's "no trade gate" is right for third-party marketplaces, which no gate can bind. Both notes are to say so.

**Settling an asset sale** (T-094 with T-097)

1. One ledger transaction writes the buyer's −price `sale` leg, held by the listing, which becomes `settling`.
2. `settleSale` goes through the queue.
3. Once it confirms (the `Listing` closed and the buyer the owner), the seller's +price `sale` and −fee `market_fee` are written and the listing is `sold`. If it is refused because the seller delisted on chain first, the buyer's `reversal` is written and the listing is `closed`.
4. After a crash, a `settling` listing is resolved from the chain: with the listing gone and the buyer the owner, step 3; with the listing still there, the call is sent again; with the listing gone and the seller still the owner, the reversal.

A goods sale is one ledger transaction: the buyer −price, the seller +price and −fee, and the goods into the buyer's pack (or vault, when the pack is at its limit; `carry` if neither has room).

**Ends.** At `expiresBell` the listing closes: the authority delists an asset, and goods return to the seller's vault, past its slot count if need be (no deposit until it is back under). A seller's death closes its listings before its estate is settled (C19). An owner's own `delist` on chain closes its listing on the board when the indexer sees `ItemDelisted`.

**Code that must change**

- net: T-094 the board, the routes, the fee, the gate, the held leg and its recovery, and expiry.
- chain: T-097 `list_item`, `settle_sale` and `delist`, and the hooks `listItemTx`, `settleSale` and `delist`, idempotent on retry.
- client: T-106 the listing board, buying, the seller's listings, the fee preview, the gate's state, and signing `list_item` through the Wallet autoload.

## C18. Calendar and Tithe (new 2026-11-28)

The tax that kills, counted on a calendar the chain already keeps. Owner: net (`server/src/city/tithe.ts`). The chain records each settled year and writes a condemnation (C6, T-098); the client shows it all from the character's first Bell.

**The calendar.** A character's age is `bells_entered` (C10), so time passes only for a character that enters. Year y is entered Bells 12(y − 1) + 1 to 12y, and the year shown is `bells_entered ÷ 12 + 1`.

**The amount.** T(y) = min(60,000 + 30,000 × (y − 1), 300,000) × rate ÷ 100, computed only by `titheFor(year, race)` (G7):

| Race | Rate | Deferrals in life | Year 1 | Year 2 | Year 9 and later |
|---|---|---|---|---|---|
| Human | 80 | 0 | 48,000 | 72,000 | 240,000 |
| Barbarian | 120 | 0 | 72,000 | 108,000 | 360,000 |
| Dwarf | 100 (90 as a registered smith, from M4) | 0 | 60,000 | 90,000 | 300,000 |
| Beastfolk | 100 | 2 | 60,000 | 90,000 | 300,000 |
| Elf | 100 | 3 | 60,000 | 90,000 | 300,000 |
| Dragonkin | 0 | 0 | 0 | 0 | 0 |

**Due.** Year y falls due at the Noonfall of the character's 12y-th entered Bell: in `settleRun` for the descent whose `record_descent` brings `bells_entered` to 12y, after `drop` and `board`. A character that dies in that descent owes nothing.

**Paid** whole, from earned shards only (C14), or not at all: a `tithe` debit keyed `tithe:<asset>:<year>`, then `recordTithe(asset, y, T, false)`. A Dragonkin's year is recorded with 0 and no entry, so `tithe_year` always follows the calendar.

**Grace.** Unpaid, the debt is T and the character may enter two grace Bells. Entering the g-th (g = 1, 2) makes the debt T × (100 + 10 × g) ÷ 100. At each grace Noonfall the whole debt is taken if earned shards cover it, and between Bells `POST tithe/pay` pays it whole. If it is still open after the second grace Noonfall, the character is condemned before its next Bell. Worked: a Human owing 48,000 with 41,000 earned enters grace; the debt is 52,800 at Bell 13 and 57,600 at Bell 14, when 58,200 earned pays it with 600 left.

*Choice:* "at each grace Noonfall all earned shards go to the debt" is read with rule 3 and the worked example: the debt is taken whole when earned shards cover it, else nothing is taken, and spending during grace is not restricted.

**Deferral.** A Beastfolk (2 in its life) or an Elf (3) may defer year y with `POST tithe/defer` before entering its 12y-th Bell. At the due Noonfall the year is recorded deferred (`recordTithe(asset, y, 0, true)`), and T(y) falls due with T(y + 1) at the 12(y + 1)-th Bell, paid together as one `tithe` entry, with grace and its surcharge on the sum. A deferred year cannot be deferred again; year y + 1 may be, which leaves T(y) due alone. *Clarified 2026-11-28 (lead, T-092):* the character account holds one owed year (`tithe_flags` bit 0), so deferring y + 1 while T(y) is carried is recorded only if T(y) is paid from earned shards at that Noonfall; if they do not cover it, the deferral lapses and T(y) and T(y + 1) fall due together as one entry, with grace and its surcharge on the sum. `tithe_year` never runs ahead of an unpaid year.

**Condemned.** `condemn(asset)` sends `condemn_character` with the Tithe as its cause, which the program refuses until the two grace Bells are spent (C6), and the epitaph names the Tithe. The estate pays the open debt first (C19). **Condemnation waits for the owner** (ROADMAP 8): the service sends it only while the server setting `TITHE_CONDEMN` is on. While it is off, the default, a character at the end of grace is barred from Bells (409 `tithe` on `POST /api/rooms` and on joining) until it pays, and nothing else changes.

**Surrender.** The owner may give a character up at any time (the C5 surrender route). It dies at once with surrender as its cause, and its estate is settled as a condemned character's is.

**The heir** starts at year 1 with no debt (C19).

**The view** `GET /api/characters/:asset/tithe`, shown from the first Bell:

```json
{ "year": 1, "bellsEntered": 5, "dueAt": 12, "bellsLeft": 7, "rate": 80, "amount": 48000,
  "deferralsLeft": 0, "deferred": null, "debt": null,
  "paid": [{"year": 1, "amount": 48000, "bell": 987654, "tx": "<signature>"}], "condemns": false }
```

During grace `debt` is `{"amount": 52800, "grace": 1, "condemnAfter": 14}`, and a deferred year shows as `{"year", "amount"}`. The character view (C5) carries `titheYear`, `titheDeferred` and `titheDeferrals`, so anyone can check the program's own rule: a living character can be condemned for the Tithe only when `tithe_year` < (`bells_entered` − 2) ÷ 12.

Not in M3: the Ashlot loan (The Lampless, M6), +5 renown for paying (M6), and the Dwarf smith's rate (M4).

**Code that must change**

- net: T-092 the calendar, `titheFor`, the due year, payment, grace, deferral, the switch, the bar and the view; G7 with T-088.
- chain: T-098 `record_tithe`, `condemn_character`, the hooks `recordTithe` and `condemn`, and the surrender transaction.
- client: T-108 the year and the Bells left on the character card, the Tithe desk with its grace warnings and deferral, and the condemned epitaph.

## C19. Heirs and the vault (new 2026-11-28)

What passes at a death, to whom, and at what duty. Owner: net (`server/src/city/estate.ts`). The chain holds the heir and the lineage (C10) and moves the assets the Guild holds (C16); the client shows the bank and the heir.

**The vault** holds the character's balance (C14: every banked shard, without limit) and its banked goods, in 30 slots that can be extended by 10 at a time to 60 (C15). A slot holds one piece, or one stack of one id. Nothing in the vault is at risk in the Hollow.

**Item assets are the wallet's.** They are never in the vault and never part of an estate: at a death they stay in the wallet for its next character (Death and Inheritance: "Item assets already in the wallet: stay there"). *Choice:* a Core asset belongs to a wallet, which outlives its character, and taking a dead character's assets for the duty would mean the program moving items out of a living player's wallet. The duty falls on the vault, which is what the notes' 30% prices.

**The heir** is a wallet: the owner's own by default, or another through `name_heir` (C6). *Choice:* "a change takes effect at the next Bell" holds because `name_heir` is refused during a descent: a change always lands before the next lock, so no pending heir is stored. **Another player's wallet waits for the owner** (ROADMAP 7): the heir route refuses one (403 `heir_wallet`) while the server setting `HEIRS_ANY_WALLET` is off, the default.

The heir's character is the heir wallet's living character when the death is settled, or else its next character once that has chosen its class; the estate waits for it. That next character's roll records the dead one as its parent (C10 `Lineage`).

**The heirloom.** One piece or asset sealed at the bank for 1,000 (C15). While sealed it is never listed or sold to the Assay House, and a party mate who takes it from its carrier's remains can only return it. Otherwise it passes like anything else of its kind.

**At a death** (`record_descent` with a death, or `condemn_character`, reached through `settleRun` or `onCharacterDied`), these steps run in order, each keyed `death:<asset>:<step>` (C14):

1. **Listings:** the dead character's listings close (C17).
2. **The open Tithe** (C18), if a debt or a due year is unpaid: taken from earned shards, then marked, then the vault's goods at assay, highest first, with no change given (`tithe`). *Choice (the Tithe on death):* this holds for every death, in the Hollow or condemned, as Death and Inheritance and The Tithe are both to say. An open debt never passes to the heir and is collected from the estate before the duty, so a death is never a way out of a debt; a year not yet due is never charged.
3. **The estate:** the remaining shards and the vault's goods, plus the pack's goods when the death is in the city (a condemned or surrendered character carries nothing into the Hollow, so its pack is at home). Its assayed value is A = the shards + each good at assay (C15), and the duty is (A × 30 + 99) ÷ 100, rounded in the city's favour.
4. **The duty** is paid from the estate's shards first (`death_duty`). If they cover it, the vault **opens**: the rest of the shards pass (`inheritance`), and the goods move into the vault of the heir's character. If not, every shard goes to the duty, and the vault stays **sealed** with its goods, owing duty − shards.
5. **A sealed vault** opens when the heir's character pays the rest through `POST inheritance/redeem` (`death_duty`). If it is still sealed when that character's first Tithe falls due (its 12th entered Bell), it is **forfeited** and its goods are destroyed (the Blind Auction's city lots, later).

| Vault | A | Duty | Outcome |
|---|---|---|---|
| 40,000 shards, goods at 60,000 | 100,000 | 30,000 | Open: 10,000 shards and every good pass |
| 5,000 shards, goods at 95,000 | 100,000 | 30,000 | Sealed: 5,000 taken, 25,000 owed by the heir |
| 4,321 shards | 4,321 | 1,297 | Open: 3,024 pass |

**Remains within the party** (M3's part of Ghosts and Remains; strangers' remains are C24, in M6). What a dead delver carried in and a party mate carries out (C11 `taken`) is held at the Guild: an asset in Guild custody (C16), a good in a Guild row. The finder chooses in the city (`POST finds/:id`):

- **Keep:** pays 10% of assay (`salvage_duty`) and receives it (`release_item` to its wallet, or into its pack).
- **Return:** receives 2% of assay (`bounty`), and the piece waits at the Guild for the dead one's heir.

*Choice:* the choice is made in Dunmarrow, as Ghosts and Remains rule 9 has it, so `record_descent` hands every such piece to the Guild rather than to the finder, and a Keep is one more chain write. A piece not chosen before the finder's next lock is Returned, which costs the finder nothing. A sealed heirloom is always Returned. Stacks taken from remains are the taker's, with no duty.

**Returned goods** wait for the heir's character, which redeems each for 10% of its assay (`redeem_fee`), or 20% for the goods of a death in a sealed rift, which go to the Guild whole (Ghosts and Remains rule 17). Any not redeemed by that character's first Tithe are forfeited: an asset burnt (`burn_item`, its rent to the purse of the wallet that owned it), a good destroyed.

**Routes** (C15): `GET inheritance` returns `[{"from": "<dead asset>", "name", "state": "sealed" or "waiting", "owed": 25000, "goods": [...], "returned": [{"item", "fee"}], "forfeitAt": 12}]`; `POST inheritance/redeem` with `{"from"}` pays a sealed vault's rest, and with `{"item"}` redeems one returned piece; `POST finds/:id` takes `{"keep"}`.

Not in M3: the quarter of renown (M6), the Codex, the grave-walk and strangers' remains (C24), the Barbarian's Last Gift (M4), and lockers.

**Code that must change**

- net: T-090 the vault, the heir's character, the death steps, the duty, sealing, redemption, forfeits, finds and returned goods.
- chain: T-099 `name_heir`, the heir route and `Lineage`; T-096 Guild custody in `record_descent`, `release_item` and the forfeit's `burn_item`; T-098 `onCharacterDied` from the indexer, for condemnations and surrenders.
- client: T-102 the bank panel (the vault and its slots, the heirloom seal, the heir), the finder's choice and the heir's redemptions; T-108 lineages on the epitaph wall.

## C20. Bloodlines (new 2026-11-28)

A race mechanic is dealt in part, bought in part with shards and time alive in the Hollow, and chosen in part. This contract fixes where each part lives, what the simulation receives, how the band caps bind it in staked play, and the Barbarian's Last Gift. Owner: chain (the program and `server/src/chain/`). The sim applies it (C9 M4), the net lane sells it (C15 M4) and the client shows it. M4 covers Barbarians, Beastfolk and Dragonkin; Humans, Elves and Dwarves join in M5 (Bloodline v2, in the reserved bytes).

**Where each part lives**

| Part | Race | Where | Written by |
|---|---|---|---|
| Clan, Called or Uncalled, the pact's type | Beastfolk | the `bloodline` stream of `creation_seed` (C10 M4) | nobody: anyone recomputes them; `open_bloodline` copies clan and called |
| The clan packet, the pact seed, the heart reserve | Beastfolk, Dragonkin | the deal v2's chips (C10 M4) | `reveal_character` |
| Mark stage, branch, Raw Mark | Barbarian | `Bloodline` | `write_bloodline` after the ledger's debit; `record_descent` serves Raw Mark |
| Pact, beast stage, its last Bell | Beastfolk | `Bloodline` | `write_bloodline` |
| Words, in the order learned | Dragonkin | `Bloodline` | `write_bloodline` |
| Heart set | Dragonkin | `Bloodline` (the Body set until it exists) | `set_heart`, the owner's, free |
| A Last Gift | a Barbarian giver, a receiver of any race | `Gift`, then slot 0 of the next character | `last_gift`, then `roll_character` |

*Choice:* the owner's free choice, the heart set, is signed by the owner as `train` is, and every step that costs shards is written by the authority after the ledger's debit, as `delete_essence` is. The server cannot move a heart set, and a player cannot skip a price.

*Choice:* a second account rather than a third realloc of `Character`. Only three races need it in M4 and six in M5, the roll's cost stays the canon's "about 0.0065 SOL" for everyone, and the account has room for M5's Keen, wisps and attuned relics.

**`Bloodline`, 128 bytes** (Borsh, no padding; PDA `["bloodline", asset]`)

| Offset | Size | Field | Type | Meaning |
|---|---|---|---|---|
| 0 | 8 | discriminator | | |
| 8 | 1 | `version` | u8 | 1 |
| 9 | 32 | `asset` | Pubkey | The character |
| 41 | 1 | `race` | u8 | Copied from the character at the open |
| 42 | 1 | `deal` | u8 | 1 or 2: the deal that dealt it (`DEAL_V2_SLOT`) |
| 43 | 1 | `clan` | u8 | Beastfolk: 1 Ember Lynx, 2 Tar Bear, 3 Snow Hare, 4 Slate Wolf; else 0 |
| 44 | 1 | `called` | u8 | Beastfolk: 1 Called (v2 deals only); else 0 |
| 45 | 1 | `marks` | u8 | Barbarian: stages bought, 0 to 6 |
| 46 | 1 | `branch` | u8 | 0 none, 1 ember, 2 iron, 3 feral (from stage 3) |
| 47 | 4 | `raw_ticks` | u32 | Raw Mark ticks still to serve on the newest stage; 0 = set |
| 51 | 1 | `pact` | u8 | Beastfolk: 0 none, 1 summon, 2 empower, 3 sense |
| 52 | 1 | `beast` | u8 | The beast's stage, 0 to 5 |
| 53 | 2 | `beast_bells` | u16 | `bells_entered` when the last stage was reached |
| 55 | 1 | `heart` | u8 | Dragonkin: 1 body, 2 mind, 3 spirit; 0 for a v1 deal (no reserve) |
| 56 | 1 | `words` | u8 | Two bits per Word learned, the first at bits 0 and 1: 0 Stay, 1 Fall, 2 Burn, 3 Mend |
| 57 | 1 | `words_learned` | u8 | 0 to 4 |
| 58 | 2 | `heart_silent_until` | u16 | Skysteel (later): the `bells_entered` before which the reserve is missing; 0 |
| 60 | 2 | `skysteel_year` | u16 | Skysteel (later): the last Tithe year an ingot was forged; 0 |
| 62 | 1 | `bump` | u8 | |
| 63 | 65 | `reserved` | [u8; 65] | Zero: M5's Keen ranks and proving hits, the wisp, the attuned relic and its waking Bell |

Rent 1,781,760 lamports, paid once by the owner (the payer is listed for the owner: ROADMAP 9).

**Instructions** (C6 M4 lists signers and errors)

- **`open_bloodline()`**: accounts owner (pays), character, bloodline (created), system program. The owner's character (`NotOwner`), alive and not in a descent (`NotAlive`, `InDescent`). Writes `race`; `deal` 2 when `hash_slot` ≥ `DEAL_V2_SLOT`, else 1; for a Beastfolk `clan` and, for a v2 deal, `called`, from the `bloodline` stream; for a v2 Dragonkin `heart` 1. Emits `BloodlineOpened {asset, race, deal, clan, called}`.
- **`set_heart(set)`**: accounts owner, character, bloodline. A Dragonkin (`WrongRace`) of a v2 deal (`NoHeart`), alive and not in a descent; `set` 1 to 3 (`InvalidChoice`). Writes `heart`. Emits `HeartSet {asset, set}`. The set locks at the gate because the sheet is read when `begin_descent` confirms (C4).
- **`write_bloodline(op, arg)`**: accounts authority, config, character, bloodline. The authority (`Unauthorized`); alive and not in a descent. Emits `BloodlineWritten {asset, op, arg, value}`.

| op | Race (`WrongRace`) | Checks, in order | Writes |
|---|---|---|---|
| 1 mark | Barbarian | `marks` < 6 (`StageMax`); `raw_ticks` = 0 (`RawMark`); `arg` 1 to 3 when the new stage is 3, else 0 (`InvalidChoice`) | `marks` + 1; `branch` = `arg` at stage 3; `raw_ticks` = `RAW_MARK_TICKS` of the new stage |
| 2 pact | Beastfolk | `called` = 1 (`NotCalled`); `pact` = 0 (`PactTaken`); `level` ≥ 2 (`LevelTooLow`) | `pact` = the type of the third `bloodline` draw (1 summon, 2 empower, 3 sense); `beast` 1; `beast_bells` = `bells_entered` |
| 3 feed | Beastfolk | `pact` > 0 (`NoPact`); `beast` < 5 (`StageMax`); `bells_entered` ≥ `beast_bells` + 3 (`TooSoonToGrow`) | `beast` + 1; `beast_bells` = `bells_entered` |
| 4 word | Dragonkin | `arg` 1 to 4 (`InvalidChoice`); not already learned (`WordKnown`); `words_learned` < 4 (`StageMax`); `level` ≥ `WORD_LEVELS[words_learned]` (`LevelTooLow`) | its two bits at position `words_learned`; `words_learned` + 1 |

The program computes the pact's type and the Raw Mark's length itself, so the server chooses neither, and prices never reach the chain (C15 M4).

- **`record_descent`** takes `raw_served` off `raw_ticks` (C6 M4), so the pain is served only by verified time in the Hollow.

**The sheet** (C9 M4) is built by `sheetOf` from the `Bloodline`, or, when there is none, from the deal: a v2 Beastfolk's `clan` and `called`, and a v2 Dragonkin's `heart` `body`.

**Band caps.** A race mechanic is priced in bp-equivalents and capped per band (Races Overview), and `test_margin.gd` adds it at the cap to every corner loadout:

| Band | I | II | III | IV | V |
|---|---|---|---|---|---|
| Cap (bp-equivalent) | 40 | 80 | 120 | 160 | 200 |
| Barbarian: mark stages (20, 20, then 30 each) | 2 | 3 | 4 | 5 | 6 |
| Beastfolk: beast stage (40 each) | 1 | 2 | 3 | 4 | 5 |
| Dragonkin: Words known (40 each) | 1 | 2 | 2 | 3 | 4 |

The open Hollow applies the whole mechanic. A pool attempt's sheet carries it at the pool's band with the dormant stages left out (C9 M4), and `Budget.audit` refuses more in a sealed rift (ERR_BLOOD). Effects that only inform, such as the clan senses, are bounded by their radius and duration and not priced. The heart reserve is part of the 900 bp, not a mechanic.

**The Last Gift** (Barbarians rule 7)

- **`last_gift(slot)`**: signed by the owner (pays) and the authority; accounts owner, authority, config, character, wallet record, gift (created at `["gift", asset]`), system program. Checks, in order: the owner (`NotOwner`); alive and not in a descent (`NotAlive`, `InDescent`); a Barbarian (`WrongRace`); `level` ≥ 4 (`LevelTooLow`); `tithe_year` ≥ 1 with bit 0 of `tithe_flags` clear (`TitheUnpaid`); the slot filled (`SlotEmpty`) with an `id` below `LORD_ESSENCE_MIN` (`LordEssence`). The authority signs only after refusing an essence that itself arrived by a Last Gift (the `Gift` whose `child` is this character names it) and a request without the typed name and the second confirmation (C15 M4). Effects: the `Gift` below, with `next_index` = the wallet record's `characters`; the death as `condemn_character` writes one, with cause `CAUSE_LAST_GIFT` (65,283); `living` emptied and `deaths` + 1. Emits `LastGiftMade {asset, slot, id, colour}` and `CharacterDied` with a zero input hash.
- **`Gift`, 115 bytes:** discriminator 8, `version` u8 at 8 (1), `giver` Pubkey at 9, `wallet` Pubkey at 41, `next_index` u32 at 73, `essence` [u8; 5] at 77 (the giver's `EssenceSlot`, its rated grade and colour kept), `child` Pubkey at 82 (zero until claimed), `bump` u8 at 114. Rent 1,691,280 lamports, paid by the giver's wallet; never closed.
- **`roll_character`** takes an optional `gift` after `parent` and `lineage`: its `wallet` must be the roller and its `next_index` this roll's index (`NotGiftee`), and its `child` zero (`GiftClaimed`). It writes slot 0 of the new `Character` from `essence` and sets the gift's `child`; `CharacterRolled` gains `gift` (the giver, default when none). A roll made without it loses the gift for ever, since the wallet's next character is that roll's; the server builds every roll of a waiting wallet with it (C5 M4).
- The new character is revealed holding the essence in its one slot, with the same active. It earns every level by first kills and absorbs nothing before level 2, because its one slot is full. A gifted essence above a pool's best grade bars it from that pool, since its rated grade is kept.
- The estate passes by C19 to the heir, as for any death in the city. The gift goes only to the giver's own wallet ("the Last Gift goes only to the giver's own next character, once").

*Choice:* the gift is written into the child at `roll_character`, which the wallet signs, not at `reveal_character`, which anyone may send, so nobody but the owner can make a roll without its gift. To the player it appears at the reveal, as the note has it.

**Vectors.** `docs/vectors/deal.json` v2 (T-131, committed by sim): every case of the other four races unchanged; Beastfolk cases for each clan, Called and Uncalled, with `clan`, `called` and the pact type; Dragonkin cases with the reserve. The Rust program, its TypeScript port and `deal.gd` (T-124) must all reproduce it.

**Code that must change**

- chain: T-130 `Bloodline`, `open_bloodline`, `set_heart`, `write_bloodline`, the view and `sheetOf`; T-131 the deal v2 and its vectors; T-132 the Last Gift and `Gift`; T-133 `raw_served` in `record_descent`.
- sim: T-123 Barbarians, T-124 Beastfolk and `deal.gd` v2, T-125 Dragonkin, T-126 the band I caps in the Margin Rule.
- net: T-128 the halls and the gift desk; the sheet passes through unchanged.
- client: T-137 the halls, the heart set and the gift.
