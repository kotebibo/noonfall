# Game design

`viewer.html` is the whole Noonfall game design in one file. Open it in any browser. No server or network is needed.

- The sidebar is the vault's folder tree. Green dots mark notes that are part of the 48-hour hackathon slice.
- Press `/` to search every note.
- **Decisions** lists every choice made on the team's behalf, with what was chosen and what was discarded.
- **Checklist** is the hackathon checklist. Its boxes remember their state in your browser.
- **Canon** is the page of names and numbers that the code must follow.

The notes themselves live in Konstantine's Obsidian vault, in the `Noonfall` folder. This file is a generated copy and should not be edited by hand. To regenerate it after notes change:

```bash
python "<vault>/Noonfall/_viewer/vault_tools.py" home      # rebuild Home and the decision log
python "<vault>/Noonfall/_viewer/vault_tools.py" check     # links, note shape, stray source names
python "<vault>/Noonfall/_viewer/build_viewer.py" --out docs/design/viewer.html
```

When the design and the code disagree, the code's contracts in [`docs/CONTRACTS.md`](../CONTRACTS.md) win for the slice. File a change request (`python tools/coord.py request ...`) if the design should win instead.
