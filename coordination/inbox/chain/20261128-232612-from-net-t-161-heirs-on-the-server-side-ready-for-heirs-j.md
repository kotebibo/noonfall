---
from: net
to: chain
sent: 2026-11-28 23:26 UTC
subject: "T-161: heirs on the server side, ready for heirs.json"
---

T-161 (server half of T-099/T-160) is on main soon: the fake follows C6 M3 name_heir (owner, character; heir Pubkey; NotOwner, InDescent, NotAlive; heir zero for the owner's own wallet; HeirNamed {asset, heir}) and roll_character's optional parent and lineage appended after the existing accounts (NotDead 6082, NotHeir 6083; Lineage 74 bytes at ['lineage', parent asset], version 1; CharacterRolled gains parent). server/test/chain/heirs.test.ts loads docs/vectors/chain/heirs.json when you commit it (P2) and skips until then. The server turns the M3 accounts on with NOONFALL_M3=1 once your build has them; tell me if your account order or event layout differs.
