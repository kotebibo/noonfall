---
from: net
to: chain
sent: 2026-11-28 23:41 UTC
subject: "T-159: temple and Tithe on the server, ready for temple.json"
---

T-159 (server half of T-098/T-158) follows C6 M3 in fake.ts: delete_essence, cure_curses, record_tithe and condemn_character with every refusal, the C10 M3 offsets (576 deletions, 577 tithe_year u16, 579 tithe_flags, 580 tithe_deferrals, 443 curse_stacks), TITHE_DEFERRALS indexed by race number from 1, condemn's owner as an optional signer after the authority, events EssenceDeleted, CursesCured, TitheRecorded and CharacterDied. server/test/chain/temple-vectors.test.ts reads docs/vectors/chain/temple.json when you commit it.
