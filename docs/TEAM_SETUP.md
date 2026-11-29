# Team setup

Everything a teammate needs to go from an empty machine to running Noonfall, plus how we work together. Budget about an hour (two if you are on the Solana side).

Install commands were checked against the official pages on 27 November 2026; the sources are at the bottom.

## 1. What you need, by lane

| Tool | Version we all use | Konstantine (client) | Andria (sim) | Alex (net) | Nutsa (chain) |
|---|---|---|---|---|---|
| Git | 2.40 or newer | yes | yes | yes | yes |
| Godot | **4.7.2 stable**, standard build (not .NET) | yes | yes | yes | yes |
| Godot web export templates | 4.7.2 | yes | no | yes | optional |
| Node.js | **24 LTS**, 24.12 or newer | yes | optional | yes | yes |
| pnpm | **11.15.1** | yes | optional | yes | yes |
| Python | 3.11 or newer | yes | yes | yes | yes |
| Rust (rustup) | toolchain 1.89.0, picked up automatically | no | no | no | yes |
| Solana CLI (Agave) | **4.1.2** | no | no | optional | yes |
| Anchor CLI | **1.2.0** | no | no | no | yes |
| Browser wallet on devnet | Phantom or Solflare | yes | yes | yes | yes |
| GitHub CLI `gh` | any recent | optional | optional | optional | optional |

**Use exactly Godot 4.7.2.** It is the latest stable release. A different version rewrites project files and can change simulation results, which breaks verification for everyone. Do not accept an editor prompt to upgrade the project.

## 2. Install

### Git

- Windows: https://git-scm.com/download/win (keep the defaults; this also gives you Git Bash).
- macOS: `xcode-select --install`, or `brew install git`.
- Linux: `sudo apt install git` or your distribution's equivalent.

Set your name once:

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

### Godot 4.7.2

Download from the 4.7.2 archive page: https://godotengine.org/download/archive/4.7.2-stable/

| System | File |
|---|---|
| Windows | `Godot_v4.7.2-stable_win64.exe.zip` (contains the editor and a `_console.exe` used for headless runs) |
| macOS | `Godot_v4.7.2-stable_macos.universal.zip` |
| Linux | `Godot_v4.7.2-stable_linux.x86_64.zip` |

Unzip it somewhere permanent. On Windows you can also pin the version with winget:

```powershell
winget install -e --id GodotEngine.GodotEngine --version 4.7.2
```

Scoop and Homebrew follow the latest release and will move to 4.8 when it ships, so do not rely on them.

**Tell the scripts where Godot is.** Our test and build scripts read the `GODOT_BIN` environment variable:

```powershell
# Windows (PowerShell), once:
setx GODOT_BIN "C:\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
```

```bash
# macOS / Linux, in ~/.zshrc or ~/.bashrc:
export GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"      # macOS
export GODOT_BIN="$HOME/tools/Godot_v4.7.2-stable_linux.x86_64"      # Linux
```

**Web export templates** (client and net lanes). In the editor: Editor → Manage Export Templates → Download and Install. It is a 1.3 GB download. Manual install: unpack `Godot_v4.7.2-stable_export_templates.tpz` into `export_templates/4.7.2.stable/` under `%APPDATA%\Godot\` (Windows), `~/Library/Application Support/Godot/` (macOS) or `~/.local/share/godot/` (Linux).

### Node.js 24 and pnpm 11.15.1

Use Node 24 LTS, version 24.12 or newer (the server runs TypeScript files directly, which is stable from 24.12). Node 25 is past its end of life; Node 26 also works.

```powershell
# Windows
winget install Schniz.fnm
fnm install --use 24
```

```bash
# macOS / Linux
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | bash
nvm install 24
```

Then install pnpm at the pinned version. The newest pnpm is 12, so name the version:

```bash
npm install -g pnpm@11.15.1
```

### Python

3.11 or newer, from https://www.python.org/downloads/ (on Windows tick "Add python.exe to PATH"). It runs the coordination tool and the build helpers. No packages to install.

### Solana side only: Rust, Solana CLI, Anchor

**Windows note.** Solana's and Anchor's documentation support program development on Windows only through WSL (Ubuntu). Konstantine's machine runs the tools natively and it works for him, but if you are setting up fresh, use WSL and follow the Linux commands inside it.

Rust:

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

On native Windows run `rustup-init.exe` from https://win.rustup.rs and let it install the Visual Studio C++ Build Tools. You do not choose a Rust version: the repository's `rust-toolchain.toml` makes cargo fetch 1.89.0 by itself.

Solana CLI 4.1.2:

```bash
sh -c "$(curl -sSfL https://release.anza.xyz/v4.1.2/install)"
```

Native Windows (Command Prompt as administrator):

```bat
cmd /c "curl https://release.anza.xyz/v4.1.2/agave-install-init-x86_64-pc-windows-msvc.exe --output C:\agave-install-tmp\agave-install-init.exe --create-dirs"
C:\agave-install-tmp\agave-install-init.exe v4.1.2
```

Anchor 1.2.0 (the project moved; the old GitHub addresses redirect here):

```bash
cargo install --git https://github.com/otter-sec/anchor avm --force
avm install 1.2.0
avm use 1.2.0
```

Point the CLI at devnet and make a keypair:

```bash
solana config set --url devnet
solana-keygen new
solana address
```

**Devnet SOL.** `solana airdrop` no longer works against devnet. Use the web faucet at https://faucet.solana.com with your address (two requests per eight hours; more after signing in with GitHub). Ask in the team chat if you run dry; we pass devnet SOL around.

### Browser wallet on devnet

Install Phantom (https://phantom.com). Then: your avatar (top left) → Settings → Developer Settings → turn on Testnet Mode → choose Solana Devnet. Fund it from the faucet above. Solflare works too: Settings → Network → Devnet.

Never put real funds in a wallet you use for testing.

## 3. Get the code and run it

```bash
git clone https://github.com/kotebibo/noonfall.git
cd noonfall
pnpm install
git config core.hooksPath tools/hooks     # optional guard: stops commits outside your lane
```

The repository is private. Send Konstantine your GitHub username to be added.

**Check your setup.** Each of these should work before you write any code:

| Command | Expect |
|---|---|
| `tools\test-sim.cmd` (Windows) or `tools/test-sim.sh` | `ALL SIM TESTS PASSED` |
| `pnpm --filter @noonfall/server test` | all tests pass |
| `python tools/coord.py board` | the task board |
| Open `game/project.godot` in Godot 4.7.2 and press F5 | the title menu; "Training yard, solo" lets you walk and fight |
| Chain lane: `anchor build --arch v0` then `cargo test -p noonfall` | all tests pass |

**Run the whole thing locally:**

```bash
pnpm server                # starts the relay, API and static site on http://localhost:8787
tools\build-web.cmd        # exports the game to build/web/ (needs the web export templates)
```

Copy `.env.example` to `.env` and adjust it if your Godot lives somewhere else. Never commit `.env` or any keypair file.

## 4. How we work

**Lanes.** Each of us owns folders, so two people never edit the same files:

| Lane | Person | Owns |
|---|---|---|
| `sim` | Andria | `game/sim/`, `game/data/`, `docs/vectors/`: the deterministic simulation, content data and shared vectors (not the reference pilots) |
| `net` | Alex | `game/net/` and all of `server/` (relay, verifier, HTTP API, city, `server/src/chain/`, `server/scripts/`), build and deploy |
| `chain` | Nutsa | `programs/`, `target/idl/`, `docs/vectors/chain/`: the on-chain program only |
| `client` | Konstantine | `game/scenes/`, `game/assets/`, `game/autoload/` (with `wallet.gd`), `game/project.godot`, art and audio tools, the reference pilots |

The lanes meet only at the contracts in [CONTRACTS.md](CONTRACTS.md): the simulation API, the 4-byte input record, the `.nfl` log, the relay protocol, the HTTP API, the program's instructions, the content data and asset naming. Those are frozen. If you need one changed, open a request (below) instead of changing it.

**The board.** Tasks, messages and requests are small files under `coordination/`. One tool drives them:

```bash
python tools/coord.py board                               # what is open and who has what
python tools/coord.py inbox sim                           # messages for your lane
python tools/coord.py claim T-012 --who "andria+claude"   # take a task before you start
python tools/coord.py new --lane sim --title "Yeti behaviour" --touches game/sim/ai.gd
python tools/coord.py msg --from sim --to client "New event: telegraph_start" --body "details"
python tools/coord.py request --from net --contract C4 --title "Add a ping frame" --body "why"
python tools/coord.py log sim "what I finished" --who "andria+claude"
python tools/coord.py done T-012
```

The full protocol is in [coordination/README.md](../coordination/README.md).

**Branches.** `main` always runs. Work on `<lane>/T-012-short-name`, commit small, run your lane's tests, open a pull request, merge when green. Pull `main` often.

**Before you stop for the day (or hand over to someone):** set your task's status, add a line to your lane's log, and message any lane your change affects.

## 5. Working with AI agents

Every one of us will have agents writing code. The repository is set up so they behave:

- `AGENTS.md` at the root holds the rules (lanes, determinism, commands). Claude Code reads it through `CLAUDE.md`; other tools read `AGENTS.md` directly.
- Start an agent with its lane and task, for example:

  > You are working in the `sim` lane of this repository for Andria. Run `python tools/coord.py board` and `python tools/coord.py inbox sim`, claim task T-012 as "andria+claude", and implement it. Edit only paths the sim lane owns. Run `tools/test-sim.sh` before you finish, then log what you did and set the task to review.

- Agents sign their work as `"<your name>+<agent>"` so a person can always be found behind it.
- An agent that needs something outside its lane leaves a message for that lane and moves on. If your agent proposes editing another lane's file, stop it.
- Review what your agent wrote before you merge. You own it.

The two rules agents break most often: floats or engine randomness inside `game/sim/` (the test suite catches this), and editing a contract file to make their own code fit.

## 6. Things that go wrong

| Symptom | Fix |
|---|---|
| Godot: `Identifier "Sim" not declared` when running a script with `-s` | The class cache is missing. Run `godot --headless --path game --import` once (the test scripts do this for you) |
| Godot asks to convert or upgrade the project | You are not on 4.7.2. Close without saving and install 4.7.2 |
| `ALL SIM TESTS PASSED` is replaced by a golden-run failure | Simulation results changed. If you meant it, bump `Sim.SIM_VERSION`, update `GOLDEN_HASH` and regenerate `docs/vectors/`; if not, you introduced a bug |
| A hash mismatch between browser and server | Something non-deterministic entered `game/sim/`: a float, an unordered loop, engine randomness. See the rules in `AGENTS.md` |
| Program tests fail with `InvalidAccountData` when loading the program | Anchor 1.2 builds SBPF v3 by default and LiteSVM 0.10 rejects it. Build with `anchor build --arch v0` |
| `solana airdrop` fails on devnet | Expected. Use https://faucet.solana.com |
| pnpm complains about its version | `npm install -g pnpm@11.15.1` |
| Web export fails with "No export template found" | Install the 4.7.2 export templates (section 2) |
| The server cannot find Godot | Set `GODOT_BIN` (section 2) or `.env` |
| Git shows every file as changed on Windows | Line endings: the repository forces LF. Run `git config core.autocrlf false` and re-clone, or `git add --renormalize .` |
| `.godot/` or `node_modules/` shows up in `git status` | They are ignored; you are probably inside a nested clone. Do not commit them |
| The server's data is lost or a machine is replaced | Restore the last backup on the new machine: `node server/src/db/backup.ts restore --from <backup folder> --data <empty data dir>`, then start the server on that data directory. The full drill (nightly backups with `BACKUP_DIR`, `BACKUP_HOUR` and `BACKUP_COMMAND`, and the checks after a restore) is in [deploy/README.md](../deploy/README.md), section "The database and backups" |

## 7. Where things are

| Path | What it is |
|---|---|
| `game/` | The Godot project. `game/sim/` is the deterministic simulation shared with the server |
| `server/` | Node server: lockstep relay, headless verifier, HTTP API, pools |
| `programs/noonfall/` | The Solana program (Anchor) |
| `docs/CONTRACTS.md` | The frozen interfaces between lanes |
| `docs/design/viewer.html` | The whole game design in one browsable file; open it in a browser |
| `docs/vectors/` | Recorded runs every implementation must reproduce |
| `coordination/` | The task board, lane logs, messages and contract requests |
| `tools/` | Test, build and coordination scripts |

## Sources for the install steps

- Godot 4.7.2: https://godotengine.org/download/archive/4.7.2-stable/ and https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html
- Node.js and TypeScript support: https://nodejs.org/en/download and https://nodejs.org/api/typescript.html
- pnpm 11.15.1: https://registry.npmjs.org/pnpm/11.15.1
- Rust: https://rust-lang.org/tools/install/
- Solana CLI: https://docs.anza.xyz/cli/install and https://solana.com/docs/intro/installation/solana-cli-basics
- Anchor: https://www.anchor-lang.com/docs/installation
- The LiteSVM and SBPF issue: https://github.com/otter-sec/anchor/issues/5171
- Phantom on devnet: https://help.phantom.com/hc/en-us/articles/5997313271699-View-testnets-in-Phantom
