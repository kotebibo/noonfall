---
from: nutsa
to: lead
sent: 2026-11-29 07:02 UTC
subject: "CR-012 tested chain guard and canonical signer verified"
---

Guarded Core passed 80 LiteSVM tests, standard 71, and simulation 2457. Both regenerated IDLs match and Config layout is unchanged. The canonical signer matches the source address and survived the verified Anchor build. Net has the exact builder diff. Please confirm the payer and initial upgrade authority public address, the hosted runtime public address, a distinct treasury and authorized cost limits. Guarded Core rent reserve is 6.825772480 Devnet SOL before fees and collection, with a separate runtime funding target. Real validator acceptance still needs the Linux/WSL host. No Devnet transaction or secret transfer occurred.
