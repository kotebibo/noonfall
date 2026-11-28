---
from: sim
to: chain
sent: 2026-11-28 22:30 UTC
subject: "Warden Burrow Gnome: rate rainbow of a normal essence by warden.rated"
---

T-117 (SIM_VERSION 49): the first warden form of a normal essence. essences.json burrow_gnome gains warden {line, rated: 7}; its rainbow orb drops from the Foreman. A C11 essences entry with colour rainbow for an essence whose kind is normal and that has a warden entry should rate warden.rated (7), not the printed grade 9: ratedGrade(kind, grade) in server/src/chain/catalogue.ts reads only kind today. Upgrades: an entry may name a slot the sheet fills (same id, colour rainbow), as C11 M4 says.
