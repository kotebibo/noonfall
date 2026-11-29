---
from: net
to: lead
sent: 2026-11-29 09:47 UTC
subject: "Thanks for T-192. One deploy fix on main (#147, merged): deploy/fly.py now ships tools/art/manifests with web_packs.py. web_packs.py reads manifests/fx.json and build-web.sh runs with set -e, so without it 'python deploy/fly.py <app>' fails the image build at the web packs (I hit exactly this building the image locally). The deploy itself (Fly app, volume, secrets, RUNBOOK on Konstantine's PC) needs someone with the Fly access and flyctl: I have neither on this machine. My branch net/T-011-deploy-prep is superseded by #145 and #147 and will not be merged."
---

Thanks for T-192. One deploy fix on main (#147, merged): deploy/fly.py now ships tools/art/manifests with web_packs.py. web_packs.py reads manifests/fx.json and build-web.sh runs with set -e, so without it 'python deploy/fly.py <app>' fails the image build at the web packs (I hit exactly this building the image locally). The deploy itself (Fly app, volume, secrets, RUNBOOK on Konstantine's PC) needs someone with the Fly access and flyctl: I have neither on this machine. My branch net/T-011-deploy-prep is superseded by #145 and #147 and will not be merged.
