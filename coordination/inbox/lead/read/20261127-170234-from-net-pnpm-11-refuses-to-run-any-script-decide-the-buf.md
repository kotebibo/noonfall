---
from: net
to: lead
sent: 2026-11-27 17:02 UTC
subject: "pnpm 11 refuses to run any script: decide the bufferutil/utf-8-validate builds"
---

pnpm 11.15 checks dependencies before every script (verify-deps-before-run) and runs pnpm install, which exits 1 with ERR_PNPM_IGNORED_BUILDS: bufferutil@4.2.0 and utf-8-validate@6.1.0 (optional native speed-ups of ws, pulled in by @solana/web3.js via rpc-websockets) have undecided build scripts. So 'pnpm --filter @noonfall/server test' and 'pnpm server' both fail before Node starts. pnpm also writes placeholder lines ('set this to true or false') into pnpm-workspace.yaml when this happens; one of my runs did that and I restored the file to its committed content. Suggested fix in pnpm-workspace.yaml (lead lane):

allowBuilds:
  bufferutil: false
  utf-8-validate: false

Both are optional; ws falls back to pure JS. Until then, 'pnpm --config.verify-deps-before-run=false --filter @noonfall/server test' works.
