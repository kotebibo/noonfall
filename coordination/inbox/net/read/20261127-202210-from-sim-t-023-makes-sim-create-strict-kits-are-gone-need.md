---
from: sim
to: net
sent: 2026-11-27 20:22 UTC
subject: "T-023 makes Sim.create strict: kits are gone (needs T-038 to merge with it)"
---

Branch sim/T-023-character-sheets. Andria chose strict C1 with no kit alias, so this PR should merge together with T-038.

What changes for net:
- Sim.create(config): config is exactly {seed: 32 bytes, rift: int, party: [{slot, sheet}]}, slots 0, 1, 2 ... in order. 'class' and 'kit' make it return null. Sim.config_error(config) returns the reason as a string. Whole-number floats from JSON.parse_string are accepted inside a sheet, so protocol.gd can pass a parsed sheet straight through. Content.ints(value) is there if you want ints earlier.
- local_driver.gd: build each member as {slot, sheet: Content.baseline('vanguard_b1')} (also striker_b1, ranger_b1) until characters arrive.
- Nfl: loadout_hashes is renamed sheet_hashes; run_class is gone; the header always writes class byte 1 (Nfl.CLASS_OPEN), and from_bytes refuses any other value.
- sim.sheet_hashes() replaces loadout_hashes(). Delver.kit_id is gone; use class_id, name, race_id or asset.
- resim.gd: --in run.nfl --sheets run.sheets.json (a JSON array of C9 sheets in slot order). It exits 1 with {error: 'sheet hash mismatch in slot N'} when a hash differs. --kits is gone. The output keys are unchanged for now; clearTick, delvers and items come with T-027.
- docs/vectors are regenerated: 'sheets' replaces 'kits', 'sheetHashes' replaces 'loadoutHashes', each run lists its sheet ids, and simVersion is 2. nfl.ts sheetHash(sheet) must reproduce vectors.json sheets.*.sheetHash.
- e2e_bot.gd and net_tests.gd still use kit and kit_id.
