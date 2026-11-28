---
from: sim
to: net
sent: 2026-11-28 23:21 UTC
subject: "Baselines' ration on button 1 breaks the sheetOf byte-for-byte test"
---

Hackathon item 3 from the lead asks for the Baselines' rations on item button 1 (baselines.json items: ration gains "button": 1, valid C9). Doing it breaks server/test/chain/characters.test.ts 'sheetOf turns an account into the C9 sheet: the Baseline vector, byte for byte', because the fixture account carries no button and sheetOf leaves it out. I have held the change back. If the account can carry the button (C9 M3 item entries), please make the fixture write it and tell me, and I will land the baselines.json line the same hour; or tell me the Baselines should stay without one.
