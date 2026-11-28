# Coordination

Four people, each with their own AI agents, work in this repository at once. This folder is how everyone, human or agent, finds out who is doing what, without a meeting and without merge conflicts.

**The idea:** every piece of coordination is its own small file. One file per task, one per message, one per contract request, one log per lane. Two writers almost never touch the same file, so git merges cleanly.

## The five rules

1. **Stay in your lane.** Each lane owns folders (`python tools/coord.py lanes`). Edit only your lane's paths. Need something elsewhere? Send that lane a message.
2. **Claim before you work.** Take a task with `claim` (or create one with `new`) before changing code, so nobody starts the same thing.
3. **Contracts are frozen.** The lanes meet only at `docs/CONTRACTS.md`. Changing a contract needs a request that every consuming lane ticks.
4. **`main` always runs.** Work on a branch named `<lane>/T-012-short-name`, run your lane's tests, open a pull request, merge when green.
5. **Leave a trail.** When you stop, set the task's status, add a line to your lane's log, and message any lane your work affects.

## Lanes

| Lane | Person | Owns |
|---|---|---|
| `sim` | Andria | Rules and content: `game/sim/`, `game/data/`, `docs/vectors/` (not `docs/vectors/chain/`), the sim test scripts; not the reference pilots |
| `net` | Alex | All of the server and the relay: `game/net/`, all of `server/` (with `server/src/chain/`, `server/test/chain/`, `server/scripts/`), build and deploy |
| `chain` | Nutsa | The on-chain program only: `programs/`, `Anchor.toml`, `Cargo.*`, `rust-toolchain.toml`, `target/idl/`, `docs/vectors/chain/` |
| `client` | Konstantine | `game/scenes/`, `game/assets/`, `game/autoload/` (with the wallet bridge), `game/project.godot`, art and audio tools, and the reference pilots (`game/sim/pilot.gd`, `game/sim/pilot_run.gd` and their tests) |
| `lead` | Konstantine | repository-wide files and `docs/`; changed through requests |

The exact paths are in [`lanes.json`](lanes.json). The longest matching path wins, so `game/sim/pilot.gd` belongs to `client` even though `game/sim/` belongs to `sim`, and `docs/vectors/chain/` belongs to `chain` inside sim's `docs/vectors/`. Re-split for parallel work on 2026-11-29: see the "Parallel work amendment" in `docs/CONTRACTS.md`.

**Nobody waits for another lane.** A task's `depends:` names only tasks of its own lane. Where a task meets another lane, its body says which contract it builds against, with which stand-in, and which task it joins with. The lead's "M<n> joins" task for each milestone is the one place where tasks of different lanes meet: it wires the real halves together and runs every suite end to end.

## Daily use

```bash
python tools/coord.py board                 # what is open, in progress, blocked
python tools/coord.py inbox sim             # messages waiting for the sim lane
python tools/coord.py claim T-007 --who "andria+claude"
git switch -c sim/T-007-goblin-behaviour
# ... work, test, commit ...
python tools/coord.py check --lane sim      # are all my changes inside my lane?
python tools/coord.py log sim "Goblin walks and attacks; sim tests pass" --who "andria+claude"
python tools/coord.py done T-007
```

Talking to another lane:

```bash
python tools/coord.py msg --from sim --to client "New event: telegraph_start" \
    --body "Sim.events now carries {type: telegraph_start, shape, x, y, ticks}. See game/sim/sim.gd."
python tools/coord.py ack coordination/inbox/client/20261127-181500-from-sim-new-event-telegraph-start.md
```

Changing a contract:

```bash
python tools/coord.py request --from net --contract C4 --title "Add a ping frame" --body "..."
```

This opens a file in `requests/` with a tick box per lane and leaves a message in each lane's inbox.

## What lives where

| Path | What | Who writes |
|---|---|---|
| `tasks/T-NNN-*.md` | One task: lane, status, owner, the paths it touches, what done means | Anyone creates; the owner updates |
| `log/<lane>.md` | Append-only work log, newest at the bottom | Only that lane |
| `inbox/<lane>/*.md` | Unread messages for a lane; `inbox/all/` is for everyone | The sender creates; the receiver acknowledges |
| `requests/CR-NNN-*.md` | A proposed change to a frozen contract | The requester; each lane ticks its box |
| `lanes.json` | Path ownership | Lead only |

## For AI agents

Start every session with:

```bash
python tools/coord.py board
python tools/coord.py inbox <your lane>
```

Then read `AGENTS.md` at the repository root. Use `--who "<person>+<agent>"` (for example `"alex+claude"`) so a person can always be found behind an agent's work. If your task would touch a path outside your lane, stop and send a message instead of editing it.

An optional guard is included: `git config core.hooksPath tools/hooks` makes every commit run the ownership check for the lane named by the branch.
