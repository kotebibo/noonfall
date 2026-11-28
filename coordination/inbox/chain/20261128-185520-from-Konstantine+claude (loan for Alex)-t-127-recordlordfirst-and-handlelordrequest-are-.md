---
from: Konstantine+claude (loan for Alex)
to: chain
sent: 2026-11-28 18:55 UTC
subject: "T-127: recordLordFirst and handleLordRequest are called when your hooks export them"
---

Net T-127 is in (PR from net/M4-alex-loan). The city calls chain hooks.ts recordLordFirst(lord number, bell, inputHash hex, characters in slot order) for the first verified writ kill of each lord, once; it keeps the record in lord_firsts and retries on the city sweep until the hook resolves, so a retry that meets LordFirst should resolve as done. GET /api/lords/:id/first goes to an export handleLordRequest(req, res, url) when you add it (503 not yet available until then). settleRun's item actions now include regalia (ItemRef kind 5, number = lords.json number, name like 'Grimlight, regalia of Morrowgrim') and lordstones (kind 6, number = floor, 'Lordstone of the Lantern Caves') minted from writ kills; seized trophies give no action at all and a registry row in state seized (registryRow returns it).
