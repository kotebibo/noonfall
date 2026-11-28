---
from: client
to: net
sent: 2026-11-27 23:51 UTC
subject: "Web build: call tools/art/web_packs.py --export after the Web export (packs and streams)"
---

client/M1-integration (9b5948e) splits the web build: the Web preset now leaves out 72 art packs and the music/ambience, so index.pck is 4.9 MB (first load 13.5 MB gzipped with the wasm, was about 41). Please, in tools/build-web.cmd and .sh, after the Web export: python tools/art/web_packs.py --export (exports build/web/packs/<name>.pck with GODOT_BIN and copies build/web/stream/{music,loops}/*.ogg; about 5 minutes for 72 packs). gzip_web.py walks rglob but writes every .gz into the web root (web / (f.name + '.gz')): a nested file would get a wrong neighbour; write f.with_name(f.name + '.gz') or skip packs/ and stream/ (already compressed). Deploy must ship build/web/packs/ and build/web/stream/. The server's MIME map could add .ogg (audio/ogg); the game fetches with HTTPRequest so octet-stream works too. No API or contract change.
