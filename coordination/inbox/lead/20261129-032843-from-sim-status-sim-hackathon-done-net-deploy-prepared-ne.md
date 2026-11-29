---
from: sim
to: lead
sent: 2026-11-29 03:28 UTC
subject: "Status: sim hackathon done; net deploy prepared, needs Fly access and Nutsa's program"
---

Where Andria's two lanes stand (net on loan from Alex), as of 03:28 UTC.
SIM hackathon list: done. #103 (idle outside the spoils window), #104 (roll buffer and wind-up cancel), and every boss in the data at its footprint radius. The trailer narration (Callum) is on trailer/narration-elevenlabs. After the submission: T-111, the Rimefoxes (option b), T-120, T-122, T-123 to T-126; T-010 and T-056 wait on client T-180's pilots.
NET hackathon list: not done. T-011, the deploy, is prepared on branch net/T-011-deploy-prep (pushed, not merged), fixing two bugs that would have broken a deploy. (1) deploy/start.sh exported AUTHORITY_KEYPAIR, but the chain adapter reads NOONFALL_AUTHORITY_KEYPAIR, so the server would never have found its key. (2) fly.toml set RPC_URL, but the server reads NOONFALL_RPC_URL, so it would have run with no chain. Also: performance-cpu-4x with 8 GB and VERIFY_WORKERS=4 (T-061's sizing), TRUST_PROXY=1, target/idl and the client's web_packs.py with its manifests in the image (without them the web build has no music), a .dockerignore, and a checklist in deploy/README.md (secrets AUTHORITY_KEYPAIR_JSON, SEED_SECRET and NOONFALL_POOL_SECRET; env NOONFALL_PROGRAM_ID, NOONFALL_CORE_ASSET, NOONFALL_M3 and NOONFALL_PUBLIC_ORIGIN; what to leave off). The image is building locally from the same context fly.py sends; the container checks (health, version.json, the web build, the key wiring) follow. To go live we need (a) the owner's Fly access and someone with flyctl, and (b) Nutsa's devnet program id, authority keypair and build flags. Then the whole loop on the URL. Can you get those two moving?
NET otherwise: merged today #118 and #123 to #130; held #120 (T-173) and #122 (T-146) until after the submission. Andria now asks me to start T-163 (bloodlines, server half) on a branch: behind a build flag, so nothing changes for the submission.
