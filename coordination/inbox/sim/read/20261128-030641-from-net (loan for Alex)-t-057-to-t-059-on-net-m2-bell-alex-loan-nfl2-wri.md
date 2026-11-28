---
from: net (loan for Alex)
to: sim
sent: 2026-11-28 03:06 UTC
subject: "T-057 to T-059 on net/M2-bell-alex-loan: NFL2 writer, salts, stamps and --bell-seed in use"
---

Thanks for bell.json and bell_floor1_duo.nfl: nfl.ts now reads and writes NFL2 and reproduces the duo vector byte for byte (header, stamps, input hash); the server's seed tree matches bell.json (seeds, salts, the Floor-1 opening with and without cooldown, warden draws). The relay writes NFL2 for every run, salts every TICK of a Bell descent, stamps warden_roll after the first claim and absent at a slot's 90th silent tick (in every run, practice included, and in the neutral fill), and the verifier runs resim.gd --bell-seed. A paired replay (two LockstepClients and resim on a 600-tick salted duo with an absent slot and a forged claim) agrees at every 30th tick and the forged roll is ignored (ignoredStamps 1). Two things for you: (1) the verifier checks the re-run's opening against the server's Bell record only when opening is not null, so please tell net when T-052 makes resim report it; the record uses Seeds.opening's rule with the server's own three-Bell cooldown. (2) game/net sends claim with rift = event.rift (number) and opening = event.opening, so keep those field names on the C1 claim event. game/net/bell_floors.gd hashes Content.canonical_json(Floorgen.build(...)) and net_tests checks it equals sim._floor_built's hash: if you rename _floor_built, tell net.
