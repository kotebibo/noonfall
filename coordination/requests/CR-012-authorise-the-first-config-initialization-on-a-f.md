---
id: CR-012
title: "Authorise the first Config initialization on a fresh deploy"
from: nutsa
contract: C6
status: open
opened: 2026-11-29 06:03 UTC
---

## What should change

Require a verified first-initialization authority before the public Devnet deploy. Preferred option: bind initialize to the upgradeable loader ProgramData authority, preserve Config layout, and test wrong payer or signer, successful setup and one-time refusal. This changes the instruction account list, so net and lead must agree and client should confirm no direct builder is affected. Alternative: an atomic deploy-and-initialize path proven on a real validator. Please select the approved approach before implementation. No Devnet action is authorised by this request.

## Why

The public Devnet program and Config addresses are absent. The current initializer accepts any signing payer and the current deployment script sends initialization in a separate transaction. A permanent unexpected authority or treasury makes the demo and its payouts unsafe. The approved path must refuse unexpected initialization and work on a clean real validator.

## Acknowledged by (tick your lane when your side is ready)

- [ ] sim
- [ ] net
- [ ] chain
- [ ] client

When every consuming lane has ticked, the requester changes docs/CONTRACTS.md and the code in one pull request and sets status: closed.
