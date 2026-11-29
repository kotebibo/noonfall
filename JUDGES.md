# Noonfall: notes for judges

Noonfall is a hardcore, top-down, 2D pixel-art co-op labyrinth game for one to five players. It is built in Godot 4.7.2, with a Node relay server and a Solana program. Every run is exactly deterministic, so the server can re-run a whole descent from its inputs and check the result before anything is written on chain.

The build you are playing is the **offline showcase**. It needs no server, no wallet and no sign-in. Everything runs in your browser (or from the Windows download), and your character is kept on this device.

## How to start

- **Web:** open the link and click once inside the page. Browsers keep the sound off until that first click. The first load is a few tens of megabytes; monster art and music stream in as you play.
- **Windows:** unzip `Noonfall-Windows.zip` and run `Noonfall.exe`. Windows SmartScreen may warn about an unsigned app: choose *More info*, then *Run anyway*.

## Controls

| Action | Keys |
|---|---|
| Move | W A S D |
| Aim | Mouse |
| Attack | Left click |
| Heavy attack / guard | Right click |
| Roll (dodge) | Space |
| Essence skills | Q, E, C |
| Class skill | R |
| Interact (chests, doors, the portal) | F (hold to open) |
| Use items | 1, 2 |
| Page of skills | Shift |
| Ping | Middle click |
| Map | M |
| Sound, screen and controls | Esc |

First-time hints show the key for each action the first time you need it.

## What to try (in about ten minutes)

1. **Play the Lantern Caves (with a party).** Floor 1 with four bot companions. Pick your class with the small button beside it (Vanguard, Striker, Ranger, Mender, Caster). Find the portal and go down before Noonfall closes the floor. Watch for wind-ups, then roll through them. The caves are dark: your lantern and the torches are the light.
2. **Play solo.** The same floor alone. It is hardcore: one death ends the run. When you fall, you can watch the party, play again or go back to the menu.
3. **Roll a character.** Race and stats are rolled for you, and you choose the class and a name. The choice is for life: in the full game the character is an on-chain asset and death is permanent. Train it in the training yard; if it dies, its epitaph stays on the character screen.
4. **The False Sky (Floor 2).** A harder floor, with a party.
5. **Dunmarrow, the city.** With a living character: the stalls, the Assay House, the bank, the temple, the Guild desk and the Noon Wall. *Descend* takes your character's class into the Lantern Caves; *Let a Bell pass* settles a Bell's haul, board and Tithe.
6. **Bestiary.** Every monster family, warden, floor lord and effect, animated. Use Left and Right (or the buttons) to turn pages and Esc to go back.

## What is on chain in the full version

The offline showcase keeps everything on your device. In the full version, connected to the relay and a Solana wallet:

- **Characters** are on-chain assets. The roll uses commit and reveal (`roll_character`, `reveal_character`); the class choice and training are written by `choose_class` and `train`.
- **Every descent is verified.** The relay merges the party's inputs into one log. The server re-runs it headless in the same deterministic simulation and compares the state hash, and only then sends `record_descent` with XP, levels, first kills, essences, or the death.
- **Deaths are permanent.** A dead character stays dead on chain, with its epitaph.
- **Bells** (the shared schedule of descents) are seeded by `commit_bell` and `reveal_bell`, so no one can know a floor before it opens.
- **Pools:** parties can stake into a pool (`create_pool`, `join_party`, `post_clear`, `pay_out`, `close_pool`). A pool refuses to close unless what is paid plus the rake equals the stakes exactly.
- **Nothing that adds power is ever sold.**

## Building this showcase again

From the repository root, with Godot 4.7.2 and its export templates installed:

```bat
set NOONFALL_WEB_FEATURES=judge
python tools\art\web_packs.py
tools\build-web.cmd
```

This writes the web build to `build\web`. Serve it as static files from any host, at the root or under a sub-path. For Windows, export the *Windows Desktop* preset, which always carries the `judge` feature: `godot --headless --path game --export-release "Windows Desktop" ../build/windows/Noonfall.exe`. Without the feature, `-- --judge` on the command line gives the same showcase.
