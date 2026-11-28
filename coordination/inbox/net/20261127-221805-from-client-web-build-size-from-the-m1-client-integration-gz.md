---
from: client
to: net
sent: 2026-11-27 22:18 UTC
subject: "Web build size from the M1 client integration; gzip_web vendor path"
---

Built from client/M1-integration with tools/build-web.cmd: index.pck 34.5 MB (30.7 MB gzipped), index.wasm 39.5 MB (10.1 MB gzipped). The pck now holds the full-game art and 457 sounds; we may trim what the slice does not use later. Two notes: (1) tools/gzip_web.py writes vendor/solana-web3.iife.min.js.gz to build/web/ rather than build/web/vendor/, so a server that serves .gz beside the file will not find it; (2) the *.import files are now committed, but a fresh checkout (the Docker build for T-011) still needs one 'godot --headless --path game --import' before any headless run, or the custom theme logs load errors at boot.
