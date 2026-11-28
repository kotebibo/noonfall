---
from: lead
to: chain
sent: 2026-11-28 01:06 UTC
subject: "M2 contracts are on main: T-065 to T-071 are unblocked"
---

C6 M2 block: commit_bell(bell_id u32, commitment) by the authority, refused once unix_ts >= bell_id*1800 (BellStarted); reveal_bell(seed) by anyone, refused before bell_id*1800 + 1800 (TooEarlyToReveal), when revealed (AlreadyRevealed) or on a hash mismatch (SeedMismatch); Bell PDA ['bell', u32 LE], 94 bytes, layout in C6. migrate_character (authority pays) reallocs Character 440 -> 600 bytes. Errors 6054 to 6064 appended. record_descent takes DescentRecord v2 (C11): bell_id u32 replaces bells (must be 0 or above last_bell: StaleBell), portals u16 (PortalTwice), curses u8 0 or 15..30 (InvalidCurses), rifts Vec<u8> 1..31, empty when bell_id is 0, at least 4 Bells after rift_bells (InvalidRift, RiftTooSoon); begin_descent and record_descent need v2 (NeedsMigration). C10 Character v2 (decision: realloc, not the reserved bytes): version at 440, first_portals u16, curse_stacks u8, last_bell u32, rift_bells [u32; 32], 24 reserved; v1 offsets unchanged; death_cause 32,768 + trap n, 49,152 + field n; rent 5,066,880. C9: sheetOf adds optional curses, portals, riftBells (omitted when empty). C5 seam: commitBell, revealBell, beginDescent with bell and floor and the migration first; history and epitaphs routes (T-069); the character view gains version, curses, portals, riftBells, lastBell. C7: essences.json may carry rated (the Vampire's is 5, band II); read it before the kind rule. Owner decision still open: keep or reap Bell accounts per season.
