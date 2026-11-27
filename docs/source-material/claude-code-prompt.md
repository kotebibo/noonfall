# Prompt for Claude Code: build the full game design vault

Fill in the three placeholders before pasting:

-  C:\Users\pc\Documents\Obsidian Vault\Pit Wall`: absolute path of the Obsidian vault
- on the d drive one is an ideathon the other is the game check it : absolute path of the Pit Wall repository
- me art/dev andria dev alex dev nutsa dev : the four team members and what each is good at (or write "unknown, propose roles")

Also save the research report from the earlier chat as `its here in the folder` before you start. Claude Code cannot see that chat.

---

## The task

I'm designing a game for a 48-hour hackathon with a team of four, and I want you to write its complete game design as a set of linked notes in my Obsidian vault at `<VAULT_PATH>`, inside a new folder called `Labyrinth` (a working title; propose three better ones in the overview note). The design must cover the whole game, not only the hackathon slice, because we will keep building it afterwards. Then write a build plan that splits the hackathon work across four people, and generate a single-file HTML viewer for the whole design.

This is a long job. Work through it in the order given under "Order of work", keep a progress note at `Labyrinth/_progress.md` so you can resume if the session is interrupted, and use subagents for the research and for drafting independent notes in parallel if you have them. Do not stop after a few notes: the work is finished when every note in the list below exists, links resolve, and the viewer builds.

## What the game is

A 2D pixel-art, top-down, live co-op game that combines an MMO RPG with a dungeon-crawling roguelike. Parties of one to five players enter a labyrinth that opens on a schedule, fight through floors in real time, and try to come back alive with mana stones and essences. Between runs they live in a persistent city with tax, a market and clans.

It is heavily inspired by the in-story game "Dungeon and Stone" from the Korean web novel and manhwa *Surviving the Game as a Barbarian*. The research report at `00 Sources/Dungeon and Stone research.md` documents that game's systems with source tags. Read it fully first; it is your main reference. Take the mechanics and their functions freely, and rename everything specific: places, characters, monsters, essences, bosses, numbered items, spells. Generic fantasy archetypes (barbarian, dwarf, elf, beastfolk, goblin, orc, troll, vampire, golem) are fine to keep. For every renamed element, record the source element it was derived from in that note's "Source" section, so I can trace the lineage.

The game is deliberately hardcore and unforgiving. That is the identity, so protect it when you make trade-offs:

- Your start is random: race, base stat rolls, starting zone and starting kit are rolled, not chosen.
- Death is permanent. A dead character is gone, with everything it carried.
- Knowledge is the real progression: experience comes only from the first kill of each monster type, bosses have fixed learnable patterns, and one misjudgment can kill a strong character.
- No pause, limited light, hunger inside the labyrinth, and loot that vanishes if nobody can take it.

## Four principles that every system must respect

These come from my existing game, Pit Wall, at `<PIT_WALL_REPO_PATH>`. Read its README and design docs, and inspect its deterministic simulation, input recorder, server verifier and Solana pool program, because we will reuse all of them.

1. Real-time skill decides results, and owned things only widen margins. In Pit Wall this is a published, test-enforced number (parts are worth at most 2% of lap time, and every part spends the same stat budget on trade-offs). Define the equivalent bound for this game, say how it is measured, and say what test enforces it. Random starting rolls must distribute one fixed budget differently; they must never make one character strictly better than another.
2. Results are verifiable. The simulation is whole-number maths at a fixed tick rate. Co-op uses deterministic lockstep: clients send only inputs, a relay orders them per tick, and the server re-runs the merged input log. The result, input hash, loadout hashes and seed are recorded on Solana.
3. A free player can play everything and earn everything by playing. Nothing that adds power is ever sold.
4. There is a staked, skill-based event settled by an on-chain program: the party rift pass. Parties stake an entry into a pool for a sealed rift, the best verified clears are paid, the house keeps 10%, small pools refund, and the program refuses to close unless payouts sum exactly. Include a SPEC class (issued identical loadouts) and an OPEN class (your own character).

Where the hardcore identity and these principles pull against each other, say so in the note and resolve it explicitly. Known tensions to resolve: permadeath and random rolls against fair staked events; persistent characters as on-chain records and what death does to them; the source game having no safe early exit, against hackathon sessions that must fit in minutes; carrying and win-trading in staked co-op.

## Notes to write

One note per topic, each in the folder shown. Split a note further when it passes about 1,500 words, and give each essence, race, floor, rift, boss and monster family its own note where that helps linking.

- `00 Sources/`: the research report (already there), a source-to-design rename map, and a note of what the source leaves undefined.
- `01 Overview/`: vision and pillars, the four principles and their bounds, core loop, glossary, target audience, comparable games, risks.
- `02 Character/`: stats and sub-stats with coefficients and budgets, random character creation, levelling and first-kill experience, death and inheritance.
- `03 Races/`: one note per race with traits, the unique mechanic, stat tendencies and tax treatment.
- `04 Essences/`: system rules (slots, colours, grades, no duplicates, deletion cost, guardian and floor-lord versions), then a catalogue with one note per essence and archetype build notes.
- `05 Combat/`: controls and feel, damage and armour formulas, damage types and affinities, status effects, threat, stamina and soul power, party roles, scaling for one to five players, non-essence powers.
- `06 Labyrinth/`: window schedule and timers, generation from the seed, one note per floor, hazards, hidden pieces, world events.
- `07 Rifts and Bosses/`: rift rules and loot rolls, one note per rift and per boss with phases and patterns.
- `08 Monsters/`: grades, families, behaviours, weaknesses, drops, variants.
- `09 Items/`: mana stones, equipment tiers, numbered-item equivalents, consumables, wear.
- `10 City and Economy/`: districts and facilities, currency, tax, market and fees, sinks and faucets, the guild and explorer grades.
- `11 Social/`: parties and loot rules, clans, reputation, ghosts and remains of other parties.
- `12 Solana and Verification/`: accounts and instructions for the pool program, what goes on-chain and what stays off, the verification pipeline, lockstep design, desync and disconnect rules, anti-bot and anti-collusion measures.
- `13 Monetisation/`: rift passes with worked payout examples, cosmetics, trade fee, and the never-sold list.
- `14 Hackathon/`: the build plan described below.
- `Home.md`: a map of content linking every note, plus a decision log that lists every decision callout in the vault.

Every design note uses the same shape: YAML frontmatter (`title`, `area`, `status`, `scope: slice | post-hackathon`, `tags`), a two-sentence summary, the rules, the numbers in tables, a "Hackathon slice" section saying exactly what of this ships in 48 hours, a "Source" section, open questions, and Obsidian wikilinks to related notes. Link generously, because I navigate by graph and backlinks.

The source gives almost no formulas. You have to invent the damage, armour and threat formulas, costs and cooldowns, the experience table, monster health per grade and most stat lines. Invent them concretely, with integers, and show one worked example per formula.

## Decisions

Whenever you decide something I did not specify, choose yourself and mark it with a callout so I can find and overrule it:

```
> [!decision] Short name of the decision
> **Chosen:** what you picked and why.
> **Discarded:** the alternative and why it lost.
```

Do not ask me to choose between options mid-run. The only reasons to stop and ask are a missing research report, an unreadable vault path, or a missing Pit Wall repository.

## Further research

Use web search for these and write the findings into the notes they belong to, with links:

- Target audience: who plays hardcore permadeath and extraction games, how large that audience is, what they praise and complain about, and where they gather. Look at Dark and Darker, Escape from Tarkov, Diablo hardcore, Path of Exile hardcore leagues, Noita, Elden Ring challenge communities and Korean hunter and labyrinth fiction readers.
- How shipped games solve the systems the source leaves undefined: party scaling, threat in top-down action games, bounded itemisation, extraction rules.
- Deterministic lockstep for two to five players: input delay, state-hash desync detection, disconnect handling.
- What hackathon judges reward in game entries and in Solana entries, so the demo plan aims at it.
- Skill-based staked contests: a short, general summary of how they are usually treated, flagged as something to check with a lawyer.

Say plainly where you could not find something.

## Hackathon build plan (`14 Hackathon/`)

The team is four people: `<TEAM>`. We have 48 hours, we use AI coding heavily, the game is built in Godot, all art is AI-generated pixel art, and we may reuse anything from Pit Wall. Scope is cut by size (one floor, a few monsters, one rift boss, a handful of essences), never by quality: what ships must feel finished. The presentation and live demo matter as much as the build.

Write these notes:

- **Slice definition:** exactly what is in the 48-hour build and what is not, with the demo script it must support (party of three to five joins in a browser, clears the rift, the server re-runs it, the pool pays the wallets on-chain).
- **One note per person:** their ownership, every task in order with an estimate, dependencies on the others, the definition of done for each task, and the prompts or specs they should hand to their own AI tools.
- **Interfaces:** the contracts between the four workstreams (simulation API, input-log format, verifier API, program instructions, asset naming), with the hour by which each is frozen.
- **Timeline:** hour-by-hour for all 48 hours, with integration checkpoints, a feature freeze, and rehearsal time.
- **Art requirements:** a complete asset list (characters per race, monsters, boss, tiles, effects, UI, icons for essences and items) with sprite sizes, frame counts per animation, palette, perspective, naming convention, and a consistent prompt recipe for generating them so the art matches.
- **Checklist:** a single note of checkboxes grouped by person and by milestone, covering build, integration, on-chain deployment, demo rehearsal and submission.
- **Fallback ladder:** what we cut, in order, if we are behind (for example, solo runs with ghosts if lockstep is unstable on venue wifi).
- **Pitch:** a three-minute demo script and the five slides that go with it.

## Viewer

Finally, write a small script in `Labyrinth/_viewer/` that reads every note and generates one self-contained `viewer.html`: a sidebar tree by folder, full-text search, rendered markdown with working wikilinks, a page listing every decision callout, and the hackathon checklist. Run it and confirm the file opens. I want to be able to browse the whole design and drill into any topic from that one file, and regenerate it after I edit notes.

## Order of work

1. Read the research report and the Pit Wall repository. Write `_progress.md` with the full note list.
2. Do the further research.
3. Write `01 Overview` and `02 Character` first, since everything else depends on the stat budget and the bounds.
4. Write the remaining design folders, in parallel where possible.
5. Write `12 Solana and Verification` and `13 Monetisation` against the real Pit Wall code.
6. Write `14 Hackathon`.
7. Write `Home.md` and the decision log, then check every wikilink resolves and no specific name from the source survives outside the "Source" sections.
8. Build the viewer and report what you made, what you decided, and what is still open.
