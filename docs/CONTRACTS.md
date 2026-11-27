# Contracts between the lanes

These are the only places where the four lanes touch. Code on both sides of a contract is written against this file, so a lane can change anything inside its own folders without breaking anyone else.

**A contract is frozen.** To change one, open a change request (`python tools/coord.py request ...`) and wait until every consuming lane has acknowledged it. Then change this file and the code in the same pull request.

| # | Contract | Owner | Consumers | Status |
|---|---|---|---|---|
| C1 | Simulation API | sim | net, client, verifier | frozen |
| C2 | Input record | sim | net, client | frozen |
| C3 | Merged input log (`.nfl`) and input hash | sim | net, chain | frozen |
| C4 | Relay protocol (WebSocket) | net | client | frozen |
| C5 | Server HTTP API and the headless verifier | net | client, chain | draft: fields may be added, not removed |
| C6 | Program instructions | chain | net (server), client | draft until the first devnet deploy (amended 2026-11-27) |
| C7 | Content data (`game/data/*.json`) | sim | client | draft: fields may be added, not removed |
| C8 | Asset naming | client | sim (ids only) | frozen |

Units used everywhere: **ticks** (30 per second), **pixels** (16 px tiles), **16.16 fixed point** inside the simulation (`Fx.ONE` = 65536 = 1.0), **angle units** 0 to 255 (0 = east, 64 = south, 128 = west, 192 = north; the screen's y axis points down), integers only.

---

## C1. Simulation API

File: `game/sim/sim.gd` (`class_name Sim`). The simulation is a pure object: no nodes, no floats, no engine physics, no clocks, no globals. The same script runs in the browser, in the desktop editor and headless on the server.

```gdscript
const SIM_VERSION := 1          # bump on ANY change that alters results

static func create(config: Dictionary) -> Sim
# config = {
#   "seed":  PackedByteArray (32 bytes),
#   "rift":  int   (rift id, see C7; 0 = training arena),
#   "class": int   (0 = SPEC, 1 = OPEN),
#   "party": Array of { "slot": int 0..4, "kit": String }   # slot order, 1 to 5 entries
# }

func step(inputs: PackedByteArray) -> void
# Advances exactly one tick. `inputs` holds 4 bytes per party member in slot order (C2).

func state_hash() -> PackedByteArray      # 32-byte SHA-256 of the canonical state (see below)
func is_over() -> bool
func result() -> Dictionary
# { "outcome": "running" | "clear" | "wipe" | "enrage" | "timeout",
#   "ticks": int, "deaths": int, "bossHp": int }

func loadout_hashes() -> Array[PackedByteArray]   # one 32-byte hash per slot, for the log header
```

Read-only views for presentation (never write to them): `tick: int`, `delvers: Array[Delver]`, `monsters: Array[Monster]`, `projectiles: Array`, `telegraphs: Array`, and `events: Array[Dictionary]`, which holds what happened during the last `step` (for example `{"type": "hit", "target": id, "amount": 14}`) so the client can play effects and sound. Positions are 16.16 fixed-point pixels: convert with `Fx.to_float` in presentation code only.

**Canonical state.** `state_hash()` hashes a little-endian stream of signed 64-bit integers in this order: sim version, tick, every generator stream's state, the next entity id, then delvers in slot order and every other entity in id order, each writing its fields in declaration order. Presentation data is never included. Any new field that affects results must be written to the stream by the lane that adds it.

**Determinism rules (sim lane, enforced by `game/sim/tests/`):** `int` only; no `float`, `Vector2`, `randi`, `RandomNumberGenerator`, `Time`, `hash()`, engine physics or signals inside `game/sim/`; iterate arrays in id order; every sort has a unique tie-break; randomness only through `game/sim/rng.gd`.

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

## C3. Merged input log (`.nfl`) and input hash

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
| 42 | 1 | class (0 SPEC, 1 OPEN) |
| 43 | 1 | reserved (0) |
| 44 | 32 × players | loadout hash of each slot |

Body: groups of `[count: u8, 1 to 255][row: players × 4 bytes]`. A row is the C2 records of every slot in slot order for one tick; `count` is how many consecutive ticks used that same row. The number of ticks in the run is the sum of the counts.

**Input hash (a chain):** `h0 = SHA-256(header)`, then for every tick in order `hn = SHA-256(h(n−1) ‖ row n)` using the expanded rows. The run's input hash is the last value. An empty run's input hash is `h0`.

**Kit strings:** the header stores loadout hashes, not kit names. The server sends the kit names to the verifier beside the log (C5).

**Loadout hash:** SHA-256 of the canonical JSON of the kit object from `game/data/kits.json` (keys sorted, no whitespace, integers and strings only) followed by the sim version as decimal text: `SHA-256(canonical_json(kit) + "#" + str(SIM_VERSION))`.

Implementations: `game/sim/nfl.gd` (`class_name Nfl`) and `server/src/net/nfl.ts`. Both must pass the shared vectors in `docs/vectors/`.

## C4. Relay protocol

WebSocket at `/ws?room=<code>&token=<token>` (the token comes from joining a room, C5).

Text frames are JSON control messages:

| Direction | Message |
|---|---|
| server → client | `{"t":"hello","room":"ABCD","slot":0}` |
| server → client | `{"t":"lobby","players":[{"slot":0,"name":"...","kit":"vanguard","ready":true}],"host":0}` on every change |
| client → server | `{"t":"kit","kit":"striker"}`, `{"t":"ready","ready":true}`, `{"t":"start"}` (host only) |
| server → client | `{"t":"start","runId":"...","simVersion":1,"seed":"<64 hex>","rift":1,"class":0,"party":[{"slot":0,"kit":"vanguard"}],"lead":3}` |
| client → server | `{"t":"over","tick":1234,"outcome":"clear"}` when its simulation finishes |
| server → client | `{"t":"desync","tick":900}` when two clients report different hashes for a tick |
| server → client | `{"t":"end","runId":"...","ticks":1234,"reason":"over" \| "abandoned"}` |

Binary frames:

| Type byte | Direction | Layout | Size |
|---|---|---|---|
| `0x01` INPUT | client → server | `[01][tick u32 LE][4 bytes C2]` | 9 |
| `0x02` HASH | client → server | `[02][tick u32 LE][first 8 bytes of state_hash()]` | 13 |
| `0x03` TICK | server → client | `[03][tick u32 LE][players × 4 bytes][substituted mask u8]` | 6 + 4 × players |

Rules:

- The relay starts the clock when it sends `start`. Tick N closes at `t0 + N × 1000 ÷ 30` ms (integer division). **The relay never waits for a client.**
- At each close, a slot's record is the latest `INPUT` it sent since the previous close. With none, the relay repeats the slot's last `move`, `aim` and held buttons for at most 6 ticks, then uses the neutral record, and sets that slot's bit in the substituted mask.
- The `tick` field of `INPUT` is the tick the client believes it is aiming at. In version 1 the relay ignores it (latest input wins); it is reserved for scheduled input lead.
- Clients step their simulation only from `TICK` frames, in order. They send `HASH` every 30 ticks and on the last tick.
- A solo run goes through the relay too, so the server clock paces every run.
- When every connected client has sent `over` for the same tick, or all have disconnected, the relay closes the log and hands it to the verifier.

## C5. Server HTTP API and the headless verifier

JSON over HTTP, same origin as the web build.

| Method and path | Body | Response |
|---|---|---|
| `POST /api/rooms` | `{"name": "..."}` | `{"code": "ABCD", "slot": 0, "token": "..."}` |
| `POST /api/rooms/:code/join` | `{"name": "..."}` | `{"slot": 1, "token": "..."}` or 404 / 409 (full, started) |
| `GET /api/rooms/:code` | | `{"code", "state": "lobby" \| "running" \| "ended", "players": [...], "runId"}` |
| `GET /api/runs/:id` | | `{"status": "pending" \| "verified" \| "rejected", "result", "inputHash", "stateHash", "reason", "tx"}` |
| `GET /api/pools` | | `[{"id", "rift", "class", "band", "partySize", "entryLamports", "closesTs", "parties", "state"}]` |
| `GET /api/pools/:id` | | pool, standings and payouts |
| `POST /api/pools/:id/enter` | `{"room": "ABCD", "wallet": "<base58>"}` | `{"transaction": "<base64>"}` for the wallet to sign |
| `GET /api/health` | | `{"ok": true, "simVersion": 1}` |

**Headless verifier.** The server runs:

```
godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --kits vanguard,striker,ranger --out result.json
```

and reads:

```json
{ "simVersion": 1, "ticks": 5400, "outcome": "clear", "deaths": 0, "bossHp": 0,
  "inputHash": "<64 hex>", "stateHash": "<64 hex>", "hashes": ["<16 hex>", "..."] }
```

`hashes` holds the first 8 bytes of the state hash at ticks 30, 60, 90 and so on, and at the last tick. A run is **verified** when the header's loadout hashes match the kits, the outcome and tick count match what the clients reported, and every periodic hash matches the hashes the relay collected. Exit code 0 means the file was replayed; a malformed file exits 1 with `{"error": "..."}`.

## C6. Program instructions

Anchor program `noonfall` in `programs/noonfall`. Seeds are byte strings; numbers are little-endian.

| Instruction | Signer | What it does |
|---|---|---|
| `initialize(authority)` | deployer | Creates `Config` (PDA `["config"]`) naming the server key that may open pools and post results |
| `create_pool(pool_id, params)` | authority | Creates `RiftPool` (PDA `["pool", pool_id u64]`): rift id, class, band, party size, entry lamports per member, closing time, rake basis points (at most 2,000), minimum parties, seed commitment |
| `enter_party(party_id)` | a member **and** the authority | Creates `PartyEntry` (PDA `["party", pool, party_id u64]`) and `Membership` (PDA `["member", pool, wallet]`), and stakes the first member's entry |
| `join_party()` | a member **and** the authority | Adds a member to a party that is not yet full and stakes their entry. `Membership` makes one wallet one party per pool |
| `post_clear(clear)` | authority | Records a full party's verified clear (ticks, deaths, input hash, state hash, attempt number, at most 3 per party) and keeps the better one. Accepted until `closes_ts + 600` s or the first payout, whichever comes first |
| `pay_out(amount)` | authority | Pays one member after entries close; the program finds the member's slot from the wallet. Each member is paid at most once; the program checks the 1.5× floor, the paid-place count, first prize to the best clear and the equal split within a party. First place must be paid in full before any other prize (`payoutOrder()` in `payout.ts`) |
| `close_pool(results_hash, seed, refund)` | authority | Checks the revealed seed against the commitment and closes the pool. **Fails unless paid + rake = stakes**, and unless `refund` equals the refund the program derives itself (fewer complete parties than the minimum, or no clear posted). Rake is 0 for a refunded pool; stakes of parties that never filled are refunded and sit outside the rake base |

The authority co-signs entries so the server can tie each stake to a room and a verified party. Payout amounts are computed by the server (`server/src/chain/payout.ts`) from the published rule, and anyone can recompute them from the pool's `PartyEntry` accounts.

*Amended 2026-11-27 (lead) to match the program as built in T-004. Open differences from the design notes are tracked in T-022.*

## C7. Content data

`game/data/*.json`, read by the simulation through `game/sim/content.gd`. Integers and strings only; no floats. Ids are lowercase snake case and never change once shipped.

| File | Holds |
|---|---|
| `kits.json` | SPEC kits: id, name, sprite id, weapon, sub-stats, essences |
| `monsters.json` | Monsters: id, name, grade, behaviour, hp, speed, attacks |
| `essences.json` | Essences: id, grade, stat line, passive, actives |
| `rifts.json` | Rifts: numeric id (the `.nfl` rift id), string id, name, arena, rooms, spawns, boss |

Rift ids: 0 = `training` (the foundation's test arena), 1 = `rimehollow`.

## C8. Asset naming

`game/assets/sprites/<category>/<id>_<animation>.png`, where `<id>` is the content id from C7.

- Categories: `delver`, `monster`, `boss`, `tiles`, `fx`, `ui`, `icons`.
- A sheet is a horizontal strip of frames, one row per direction in the order down, side, up. The side row faces right and is mirrored for left.
- `game/assets/sprites/manifest.json` lists every sheet with its frame size, frame count and frames per second.
- The simulation knows only ids. It never loads an image.
