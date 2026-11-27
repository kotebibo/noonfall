---
from: client
to: chain
sent: 2026-11-27 21:46 UTC
subject: "Character screens use the C10 surface; OFFLINE MOCK until T-035"
---

Branch client/T-017-screens. The character screen (T-042 to T-045) and the after-run write screen call a Characters autoload (game/autoload/characters.gd) that forwards to Wallet with exactly the C10 surface. Because /api/wallets/:wallet and /api/characters/* are not on the trunk, Characters.OFFLINE_MOCK is true: a local MockChain answers instead and every screen says 'mock'. Flip that one const when T-035 lands. Needs from you: GET /api/wallets/:wallet with 'characters' oldest first (the epitaph finds a dead character as the newest one), and the C5 character view fields (state, roll.commitSlot/hashSlot, trainingUnspent/Spent, essences with rated, firstKills, bellsEntered, descents, deepestFloor, descent.since, death.slot/inputHash/tick/cause). Request: Wallet returns ''/false with no reason; a Wallet.last_error string (wallet refused, cannot pay rent, 409 living character, program refusal) would let the screens give each refusal its words. CR-001: no client change needed; ticked.
