import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import type { AddressInfo } from "node:net";
import { test } from "node:test";
import { PublicKey, Transaction } from "@solana/web3.js";
import * as hooks from "../../src/chain/hooks.ts";
import { defaultCityHooks, resetCityHooks } from "../../src/city/hooks.ts";
import { IDL_FEATURES, walletRecordAddress } from "../../src/chain/layout.ts";
import { createApp } from "../../src/index.ts";
import { tempDir } from "../net/helpers.ts";
import { character, funded, levelTwo, patch, signAndSend, signIn, withServer, world } from "./helpers.ts";

test("authority hooks send once per request and follow a Tithe through condemnation", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  levelTwo(w.fake, asset);
  patch(w.fake, asset, { curse_stacks: 30, bells_entered: 24 });
  hooks.useChain(w.fake);
  const deleted = await hooks.deleteEssence(asset, 0, "delete-one");
  const afterDelete = w.fake.history.length;
  assert.equal(await hooks.deleteEssence(asset, 0, "delete-one"), deleted);
  assert.equal(w.fake.history.length, afterDelete);
  const cured = await hooks.cureCurses(asset, 5, "cure-one");
  const afterCure = w.fake.history.length;
  assert.equal(await hooks.cureCurses(asset, 5, "cure-one"), cured);
  assert.equal(w.fake.history.length, afterCure);
  const account = await w.svc.mustAccount(new PublicKey(asset));
  assert.equal(account.deletions, 1);
  assert.equal(account.curse_stacks, 25);
  await assert.rejects(hooks.deleteEssence(asset, 1, "delete-one"), /idempotency key/);
  const first = await hooks.recordTithe(asset, 1, 123, false);
  assert.equal(await hooks.recordTithe(asset, 1, 123, false), first);
  const second = await hooks.recordTithe(asset, 2, 456, false);
  const afterTithe = w.fake.history.length;
  assert.equal(await hooks.recordTithe(asset, 2, 456, false), second);
  assert.equal(w.fake.history.length, afterTithe);
  patch(w.fake, asset, { bells_entered: 38 });
  const death = await hooks.condemn(asset);
  const afterDeath = w.fake.history.length;
  assert.equal(await hooks.condemn(asset), death);
  assert.equal(w.fake.history.length, afterDeath);
  assert.equal((await w.svc.mustAccount(new PublicKey(asset))).death_cause, 65281);
  for (const name of ["deleteEssence", "cureCurses", "recordTithe", "condemn"] as const) {
    assert.equal(defaultCityHooks[name], hooks[name]);
  }
});

test("a keyed write that failed can be retried under the same key", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  levelTwo(w.fake, asset);
  hooks.useChain(w.fake);
  w.fake.failNext = new Error("connection lost");
  await assert.rejects(hooks.deleteEssence(asset, 0, "retry"));
  const signature = await hooks.deleteEssence(asset, 0, "retry");
  assert.equal(await hooks.deleteEssence(asset, 0, "retry"), signature);
  assert.equal((await w.svc.mustAccount(new PublicKey(asset))).deletions, 1);
});

test("temple senders refuse a pre-M3 build", async () => {
  const w = world({ ...IDL_FEATURES, m3: false });
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  for (const call of [
    () => hooks.deleteEssence(asset, 0, "old-delete"),
    () => hooks.cureCurses(asset, 1, "old-cure"),
    () => hooks.recordTithe(asset, 1, 0, false),
    () => hooks.condemn(asset),
  ]) await assert.rejects(call(), (err: { status?: number }) => err.status === 503);
  // name_heir is M3 too: a pre-M3 build answers 503 rather than a transaction the program cannot run.
  await assert.rejects(w.svc.nameHeirTransaction(asset, owner.publicKey.toBase58(), owner.publicKey.toBase58()),
    (err: { status?: number }) => err.status === 503);
});

test("surrender requires the owner, exact name and a living character, and returns a co-signed transaction", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const stranger = funded(w.fake);
  const asset = await character(w, owner);
  await withServer(async (call) => {
    const ownerSession = (await call("POST", "/api/session", signIn(owner))).body.session;
    const strangerSession = (await call("POST", "/api/session", signIn(stranger))).body.session;
    const path = `/api/characters/${asset}/surrender`;
    const auth = (session: string) => ({ authorization: `Bearer ${session}` });
    assert.equal((await call("POST", path, { name: "Brannoc" })).status, 401);
    assert.equal((await call("POST", path, { name: "Brannoc" }, auth(strangerSession))).status, 403);
    assert.equal((await call("POST", path, { name: "brannoc" }, auth(ownerSession))).status, 400);
    patch(w.fake, asset, { state: 3 });
    assert.equal((await call("POST", path, { name: "Brannoc" }, auth(ownerSession))).status, 409);
    patch(w.fake, asset, { state: 2 });
    const reply = await call("POST", path, { name: "Brannoc" }, auth(ownerSession));
    assert.equal(reply.status, 200);
    const tx = Transaction.from(Buffer.from(reply.body.transaction, "base64"));
    assert.ok(tx.signatures.find((s) => s.publicKey.equals(w.fake.authority))?.signature);
    await signAndSend(w.fake, reply.body.transaction, owner);
    assert.equal((await w.svc.mustAccount(new PublicKey(asset))).death_cause, 65282);
    const wallet = w.fake.read("WalletRecord", walletRecordAddress(w.fake.programId, owner.publicKey))!;
    assert.ok(wallet.living.equals(PublicKey.default));
    assert.equal(wallet.deaths, 1);
    assert.equal((await call("POST", path, { name: "Brannoc" }, auth(ownerSession))).status, 409);
  });
});

test("the real city temple deletion debits shards and writes the M3 fake chain", async () => {
  const w = world({ ...IDL_FEATURES, m3: true });
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  levelTwo(w.fake, asset);
  patch(w.fake, asset, { race: 1 });
  resetCityHooks();
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0 });
  await new Promise<void>((resolve) => app.server.listen(0, "127.0.0.1", resolve));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  const post = async (path: string, body: unknown, session?: string) => {
    const response = await fetch(base + path, { method: "POST", headers: { "content-type": "application/json", ...(session ? { authorization: `Bearer ${session}` } : {}) }, body: JSON.stringify(body) });
    return { status: response.status, body: await response.json() };
  };
  try {
    const session = (await post("/api/session", signIn(owner))).body.session;
    app.ledger.write({ asset, delta: 100_000, name: "drop", key: `drop:${asset}`, ref: "run" });
    const reply = await post(`/api/characters/${asset}/temple/delete`, { slot: 0, name: "Goblin", request: randomUUID() }, session);
    assert.equal(reply.status, 200, JSON.stringify(reply.body));
    assert.equal(reply.body.paid, 50_000);
    assert.equal(app.ledger.balance(asset).balance, 50_000);
    const account = await w.svc.mustAccount(new PublicKey(asset));
    assert.equal(account.essences[0].id, 0);
    assert.equal(account.deletions, 1);
  } finally {
    await app.close();
    hooks.useChain(undefined);
  }
});
