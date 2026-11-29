---
from: client
to: net
sent: 2026-11-29 06:57 UTC
subject: "Deploy blocker 3/6: deploy/fly.py leaves tools/art/web_packs.py out, so the hosted web build has no art packs"
---

From client (T-191, the online check for the judges, 2026-11-29). Nothing in your lane was edited: the diffs below were applied only to a scratch copy of server/ and tested there (the fake chain, two headless Chrome guests through the UI, a run re-run by the verifier). Runbook: D:/Noonfall-Hackathon/online/RUNBOOK.md on the lead's PC.

deploy/fly.py:22 archives only tools/build-web.sh and tools/gzip_web.py from tools/. build-web.sh then prints 'no tools/art/web_packs.py here; every asset stays in index.pck', which is no longer true: the Web preset in game/export_presets.cfg excludes every packed file (export_filter="exclude": bosses, monster families, tiles, sfx) and the music streams, and the game loads them from packs/*.pck at run time (game/assets/packs.json). Effect: the hosted game is missing that art and sound (packs/ and stream/ answer 404). Locally the full build (export, web_packs.py --export, gzip_web.py) is 108 MB with 66 packs. Patch:

```diff
diff -ruN a/deploy/fly.py b/deploy/fly.py
--- a/deploy/fly.py	2026-11-29 10:43:24.746796900 +0400
+++ b/deploy/fly.py	2026-11-29 10:43:24.792794300 +0400
@@ -22,7 +22,8 @@
         subprocess.run(["git", "archive", "--format=zip", "-o", archive, revision,
                         "Dockerfile", "fly.toml", "deploy", "game", "server/src",
                         "server/package.json", "package.json", "pnpm-lock.yaml",
-                        "pnpm-workspace.yaml", "tools/build-web.sh", "tools/gzip_web.py"],
+                        "pnpm-workspace.yaml", "tools/build-web.sh", "tools/gzip_web.py",
+                        "tools/art/web_packs.py"],
                        cwd=root, check=True)
         with ZipFile(archive) as source:
             source.extractall(context)
```
(The Docker build stage has python3, and godot on PATH, which web_packs.py uses.)

