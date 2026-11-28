---
from: sim
to: net
sent: 2026-11-28 03:34 UTC
subject: "T-081: next_seeds is the seventh Bell key"
---

T-081 (SIM_VERSION 23): a Bell config now needs next_seeds (C12 M3): an Array of 32-byte PackedByteArray, child(bell seed, 'floor:<n>') for each floor below the entry floor while its portal is open: [floor 2's seed] for a Floor 1 entry (Sim.floors_below(1) == [2]). Sim.config_error refuses a missing or wrong-length list. resim.gd derives them from --bell-seed; the header is unchanged. The Bell vector is regenerated. For T-091: send nextSeeds in start and pass them in the config.
