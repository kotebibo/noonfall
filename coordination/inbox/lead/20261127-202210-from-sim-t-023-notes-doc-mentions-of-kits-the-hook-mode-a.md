---
from: sim
to: lead
sent: 2026-11-27 20:22 UTC
subject: "T-023 notes: doc mentions of --kits, the hook mode, and data choices"
---

- README.md and AGENTS.md still show 'resim.gd ... --kits vanguard'. The new form is '--in run.nfl --sheets run.sheets.json --out result.json' (C5).
- tools/hooks/pre-commit is not executable in git (mode 100644), so git ignores it on Linux and macOS. 'git update-index --chmod=+x tools/hooks/pre-commit' fixes it.
- Choices I made where the notes were silent: the three Baselines are race human, attuned fire, warded cold, zone north, look 0. Their firstKills are the three cave monsters, plus the yeti for the Vanguard (xp 6), and xp 3 for the other two. Weapon arcs are half-angles in angle units (axe 90 degrees = 32). Essence actives map each colour to a list, because Hoarfang's rainbow carries two. The caster's focus has only base 10; its timings are 0 and unused.
