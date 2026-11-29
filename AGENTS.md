# Working in this repository

This file is for every AI agent and every person. Read it before changing anything.

Noonfall is a hardcore, 2D pixel-art, top-down co-op labyrinth game for parties of one to five, built in Godot 4.7.2 with a Node server and a Solana program. Every run can be re-run from its inputs and checked, so **the simulation must be exactly deterministic**.

## Start of every session

```bash
python tools/coord.py board            # tasks: open, in progress, blocked
python tools/coord.py inbox <lane>     # messages for your lane
```

Then claim a task (`python tools/coord.py claim T-NNN --who "<person>+<agent>"`) or create one. The full protocol is in [coordination/README.md](coordination/README.md).

## Lanes: edit only your own paths

| Lane | Person | Paths |
|---|---|---|
| `sim` | Andria | Rules and content: `game/sim/`, `game/data/`, `docs/vectors/` (not `docs/vectors/chain/`), `tools/test-sim.*`, `tools/test-margin.sh`; not the reference pilots |
| `net` | Alex | All of the server and the relay: `game/net/`, `server/` (including `server/src/chain/`, `server/test/chain/`, `server/scripts/`), deploy and build files |
| `chain` | Nutsa | The on-chain program only: `programs/`, `Anchor.toml`, `Cargo.toml`, `Cargo.lock`, `rust-toolchain.toml`, `target/idl/`, `docs/vectors/chain/` |
| `client` | Konstantine | `game/scenes/` (including `game/scenes/pool/`), `game/assets/`, `game/autoload/` (including `wallet.gd`), `game/project.godot`, `tools/art/`, `tools/audio/`, and the reference pilots `game/sim/pilot.gd`, `game/sim/pilot_run.gd`, `game/sim/tests/pilot_acceptance.py`, `game/sim/tests/pilot_checks.gd` |
| `lead` | Konstantine | root files, `docs/`, `tools/coord.py` |

The lanes were re-split on 2026-11-29 so that every lane can work in parallel (`docs/CONTRACTS.md`, "Parallel work amendment"). The exact paths are in `coordination/lanes.json`; an exact file named there beats a folder another lane owns. `python tools/coord.py owner <path>` tells you who owns a file. If you need a change outside your lane, send a message (`coord.py msg`) and continue with something else. Do not edit it yourself.

The lanes meet only at the contracts in [docs/CONTRACTS.md](docs/CONTRACTS.md). They are frozen: propose changes with `coord.py request`.

**Depend only on contracts and your own lane.** A task's `depends:` lists tasks of its own lane only. Where your work meets another lane, build against the contract with the stand-in it names (mocks, the fake program, recorded logs, vectors) and do not wait; the lead's "M<n> joins" task wires the real halves together. If a contract is missing a detail you need to build alone, tell the lead (`coord.py msg --to lead`) rather than waiting for the other lane.

## Rules that are easy to break

**Simulation (`game/sim/`)**
- Whole numbers only. No `float`, `Vector2`, `randi()`, `RandomNumberGenerator`, `Time`, `hash()`, signals, nodes or engine physics.
- Fixed point is 16.16 through `Fx`. Durations are ticks (30 per second). Distances are pixels.
- Randomness only through `Rng` streams. Iterate in id order. Every sort needs a unique tie-break.
- Any field that affects results must be written in `write_state()`, or the state hash will not see it.
- Any change that alters results bumps `Sim.SIM_VERSION`.
- Run `tools/test-sim.cmd` (or `tools/test-sim.sh`) before every commit. It must print `ALL SIM TESTS PASSED`.

**Presentation (`game/scenes/`)**
- Read the simulation, never write to it. Floats are fine here.
- Effects and sound come from `Sim.events`, not from polling state changes.

**Server (`server/`)**
- Node 24+, TypeScript run directly by Node (erasable syntax only: no `enum`, no parameter properties, no namespaces). Imports use the `.ts` extension.
- The relay never simulates. The headless Godot re-run is the only judge of a result.

**Program (`programs/noonfall/`)**
- Build for tests with `anchor build --arch v0` (LiteSVM rejects the default SBPF v3 build).
- The pool must refuse to close unless paid + rake equals the stakes exactly. Never weaken that check.

**Everywhere**
- Typed GDScript: declare types; untyped declarations are warnings we treat as errors in review.
- Never commit secrets, keypairs or `.env` files.
- Nothing that adds power is ever sold, and nothing outside `game/sim/` may change a result.
- British spelling in docs and UI text.

## Branches and commits

- Branch: `<lane>/T-NNN-short-name`. Small commits. Pull request into `main`. `main` must always run.
- Before you stop: `coord.py status` or `done`, `coord.py log <lane> "..."`, and a message to any lane you affected.

## Commands

| What | Command |
|---|---|
| Simulation tests | `tools/test-sim.cmd` (Windows) or `tools/test-sim.sh` |
| Server tests | `pnpm --filter @noonfall/server test` |
| Program tests | `anchor build --arch v0 && cargo test -p noonfall` |
| Run the server | `pnpm server` then open http://localhost:8787 |
| Web build | `tools/build-web.cmd` |
| Re-run a recorded run | `godot --headless --path game -s res://sim/resim.gd -- --in run.nfl --kits vanguard --out result.json` |

## Scope: the full game

We are building the **full game** in the design, not only the 48-hour hackathon slice. The slice (roll, class, Lantern Caves, Rimehollow, Hoarfang, pool) is **milestone 1**, not the end. Treat the slice notes' "not in the slice" lists and the Fallback Ladder as ordering, never as a reason to drop a system. The full roadmap and the tasks after the slice arrive in `docs/ROADMAP.md` and the board; until then, finish your slice tasks, then ask the lead for the next ones. Art and sound for the whole game are being generated in `tools/art/` and `tools/audio/` on the client art branch.

## Where the design lives

The full game design is a set of notes kept outside this repository; a browsable copy is at `docs/design/viewer.html`. The numbers and names that code must follow are in the note `_canon` (first page of the viewer). Setup instructions for a new machine: [docs/TEAM_SETUP.md](docs/TEAM_SETUP.md).
