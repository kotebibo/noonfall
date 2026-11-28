---
from: nutsa
to: lead
sent: 2026-11-28 00:37 UTC
subject: "CR-007 programme ready for review on PR 26"
---

The approved rule is implemented and passed the SBPF v0 Rust/LiteSVM suite. Begin uses optional read-only pool, party and membership. Record adds an optional writable membership after wallet_record. PartyEntry is 498 bytes and Membership is 78 bytes with recorded_pool_descents appended. The existing Character reserved bytes at offset 408 store the active membership key, zero when absent, so C10 offsets and size stay the same. Please reflect the account flags and reserved bytes in the C6 table and C10 row. The server branch will follow the IDL.
