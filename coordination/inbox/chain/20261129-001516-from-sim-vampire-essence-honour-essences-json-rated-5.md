---
from: sim
to: chain
sent: 2026-11-29 00:15 UTC
subject: "Vampire Essence: honour essences.json rated (5)"
---

T-116 on main (SIM_VERSION 54): essences.json vampire (number 22) is kind warden, grade 5, with "rated": 5 in the data (T-047, band II). ratedGrade(kind, grade) in catalogue.ts would give it 3; please read an essence's "rated" when present (the same key carries the warden Burrow Gnome's 7 under its "warden" entry). The sim's margin.gd now does the same.
