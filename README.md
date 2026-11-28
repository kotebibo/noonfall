# Noonfall

A hardcore, 2D pixel-art, top-down co-op labyrinth game for parties of one to five. Your race and starting stats are rolled on chain; your class, training and essences are yours to choose, and levelling up and building your character is the core of the game. Every character is a Solana asset from its first breath, and death is permanent: a dead character stays on chain as its epitaph. Every run is re-run by the server from the players' inputs before anything is written to a character, and parties can stake a rift pass into an on-chain pool that pays the best verified clears.

Working title. Private repository; all rights reserved.

## Status

Foundation. What works today:

- A deterministic whole-number simulation at 30 ticks per second (`game/sim/`) with a test suite, a golden run and shared test vectors.
- Offline play in the editor: a training yard, three fixed kits (being replaced by rolled characters, tasks T-023 and T-038), a first monster behaviour, bots in the other party slots.
- The input log format (`.nfl`), its hash chain and a headless re-run that reproduces any recorded run.
- The contracts between the four workstreams and a coordination board for people and AI agents.

The 48-hour slice we are building towards: roll a character on chain, choose its class, reach level 2 in the Lantern Caves, spend the training, then stake a band I pool with your party, clear the Rimehollow rift, and have the server's re-run write every character's experience, essences or death on chain while the pool pays the wallets on devnet.

## Start here

| You want to | Read |
|---|---|
| Set up your machine | [docs/TEAM_SETUP.md](docs/TEAM_SETUP.md) |
| Know what you may edit and how we coordinate | [AGENTS.md](AGENTS.md) and [coordination/README.md](coordination/README.md) |
| See the interfaces between lanes | [docs/CONTRACTS.md](docs/CONTRACTS.md) |
| Read the game design | open `docs/design/viewer.html` in a browser |

## Run it

You need Godot 4.7.2, Node 24.12 or newer with pnpm 11.15.1, and Python 3.11 or newer.

```bash
pnpm install
tools/test-sim.sh            # or tools\test-sim.cmd on Windows: the simulation tests
pnpm server                  # relay, API and the web build on http://localhost:8787
```

Open `game/project.godot` in Godot and press F5 to play offline.

Re-run any recorded run, exactly as the server does:

```bash
godot --headless --path game -s res://sim/resim.gd -- --in docs/vectors/training_trio.nfl --kits vanguard,striker,ranger
```

## Layout

| Path | What it is | Lane |
|---|---|---|
| `game/sim/`, `game/data/`, `docs/vectors/` | The deterministic simulation, its content data and the shared vectors | sim |
| `game/net/`, `server/` | Lockstep client, relay, verifier, HTTP API, city, the server's chain client | net |
| `programs/noonfall/`, `target/idl/`, `docs/vectors/chain/` | The Solana program, its IDL and its vectors | chain |
| `game/scenes/`, `game/assets/`, `game/autoload/`, `game/sim/pilot*.gd` | Everything the player sees and hears, the wallet bridge, the reference pilots | client |
| `docs/`, `coordination/`, `tools/` | Contracts, setup, the task board, scripts | lead |

## How a result is verified

1. Each client sends only its inputs: four bytes per tick.
2. The relay orders the inputs per tick and never waits for a slow client. The ordered rows are the run's log.
3. Every client steps the same simulation from the same rows and reports a state hash every 30 ticks.
4. When the run ends, the server re-runs the log in headless Godot with the same scripts and compares outcome, tick count and every hash.
5. A verified result (ticks, input hash, sheet hashes, seed) is written to each character on Solana, and the pool program pays out only when payouts plus the house share equal the stakes exactly.

## Principles

1. Real-time skill decides results. Owned things only widen margins, by a published bound that tests enforce.
2. Results are verifiable.
3. A free player can play everything and earn everything by playing. Nothing that adds power is ever sold.
4. The staked event is skill-based and settled by a program. Entrants bring their own characters, and each pool admits only characters inside its band.
