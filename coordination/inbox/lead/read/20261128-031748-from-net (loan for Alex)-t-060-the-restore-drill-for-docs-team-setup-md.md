---
from: net (loan for Alex)
to: lead
sent: 2026-11-28 03:17 UTC
subject: "T-060: the restore drill for docs/TEAM_SETUP.md"
---

The server now keeps one SQLite file, DATA_DIR/noonfall.db, beside DATA_DIR/runs/ (the .nfl logs and sheets). Drill (tested in server/test/net/db.test.ts, 'the restore drill'): (1) Back up: node server/src/db/backup.ts backup --data <DATA_DIR> --to <folder>; it writes noonfall.db (a VACUUM INTO snapshot, safe while the server runs), runs/ (every log and sheets file) and backup.json (time, SHA-256 of the snapshot, runs, verdicts, logs). On Fly the server does this nightly when BACKUP_DIR is set, at BACKUP_HOUR UTC (default 3), then runs BACKUP_COMMAND with BACKUP_DIR set (the owner picks the object storage; an rclone sync is the example). (2) On a fresh machine, fetch the folder, then: node server/src/db/backup.ts restore --from <folder> --data <empty DATA_DIR>. It refuses a data directory that already has noonfall.db and a snapshot that does not match backup.json. (3) Start the server on that DATA_DIR (pnpm server, or the image with the volume mounted): migrations newer than the backup are applied at start, runs left pending are voided and their characters queued for abandon_descent, and every run, verdict and log answers at GET /api/runs/:id as before. (4) Check: GET /api/runs/<a known id> and the count in backup.json against SELECT COUNT(*) FROM runs. The same section is in deploy/README.md.
