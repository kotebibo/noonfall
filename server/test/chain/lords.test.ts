// The world's first lord kills and the lords' trophies on the fake (C5, C6, C11, C16 M4; T-171):
// record_lord_first once, a retry reading as done, the program's refusals; GET /api/lords/:id/first
// by lords.json id; a writ kill's regalia (kind 5) and lordstone (kind 6) minted by the record
// builder, a seized one never; and the M4 rifts' pools joining the series behind its switch.
import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { Keypair, PublicKey } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { CharacterService, type RunForChain } from "../../src/chain/characters.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { recordLordFirst, useChain } from "../../src/chain/hooks.ts";
import { createItemCollectionIx, recordLordFirstIx } from "../../src/chain/instructions.ts";
import { IDL_FEATURES, characterAddress, descentIdOf, itemAddress, lordFirstAddress, purseAddress, walletRecordAddress, zeroAccount } from "../../src/chain/layout.ts";
import { LAUNCH, M4_KINDS, kindId, launchKinds } from "../../src/chain/series.ts";
import { Registry } from "../../src/city/registry.ts";
import { openDatabase } from "../../src/db/db.ts";
import { withServer, world } from "./helpers.ts";

afterEach(() => useChain(undefined));

const FEATURES = { ...IDL_FEATURES, m3: true, lords: true };
const HASH = "ab".repeat(32);
const party = (n: number) => Array.from({ length: n }, () => Keypair.generate().publicKey.toBase58());

test("record_lord_first once: the account, the event, a retry with the same signature, the refusals", async () => {
  const w = world(FEATURES);
  const characters = party(3);
  const tx = await recordLordFirst(1, 42, HASH, characters);
  const account = w.fake.read("LordFirst", lordFirstAddress(w.fake.programId, 1))!;
  assert.deepEqual([account.lord, account.bell_id, (account.input_hash as Buffer).toString("hex"), account.count], [1, 42, HASH, 3]);
  assert.deepEqual((account.characters as PublicKey[]).slice(0, 3).map((c) => c.toBase58()), characters);
  assert.equal(await recordLordFirst(1, 43, "cd".repeat(32), party(1)), tx, "a retry reads as done");
  assert.equal(w.fake.history.filter((h) => h.instructions.includes("record_lord_first")).length, 1, "sent once");
  assert.deepEqual(await w.svc.lordFirst(1), { lord: 1, bell: 42, inputHash: HASH, characters, ts: Number(account.ts), tx });
  assert.equal(await w.svc.lordFirst(2), null);
  // The program refuses a second first, a lord 0 and an empty or oversized party.
  const send = (lord: number, chars: string[]) => w.fake.send([recordLordFirstIx(w.fake.programId, w.fake.authority, lord, 1, Buffer.alloc(32), chars.map((c) => new PublicKey(c)))]);
  await assert.rejects(send(1, party(1)), (e) => isProgramError(e, "LordAlreadyFirst"));
  await assert.rejects(send(0, party(1)), (e) => isProgramError(e, "InvalidLord"));
  await assert.rejects(send(2, []), (e) => isProgramError(e, "InvalidLord"));
  await assert.rejects(send(2, party(6)), (e) => isProgramError(e, "InvalidLord"));
  // The desk's own: a bad hash or party never reaches the chain.
  await assert.rejects(recordLordFirst(2, 1, "zz", party(1)), (e: { status?: number }) => e.status === 400);
  await assert.rejects(recordLordFirst(256, 1, HASH, party(1)), (e: { status?: number }) => e.status === 400);
});

test("GET /api/lords/:id/first: 404 before the kill, the record after, by id or number; a build without lords is 503", async () => {
  world(FEATURES);
  const characters = party(2);
  await withServer(async (call) => {
    assert.equal((await call("GET", "/api/lords/morrowgrim/first")).status, 404);
    assert.equal((await call("GET", "/api/lords/nobody/first")).status, 404);
    const tx = await recordLordFirst(1, 7, HASH, characters);
    const byId = await call("GET", "/api/lords/morrowgrim/first");
    assert.equal(byId.status, 200);
    assert.deepEqual([byId.body.lord, byId.body.bell, byId.body.inputHash, byId.body.characters, byId.body.tx], [1, 7, HASH, characters, tx]);
    assert.deepEqual((await call("GET", "/api/lords/1/first")).body, byId.body);
    assert.equal((await call("GET", "/api/lords/old_hollowmaw/first")).status, 404);
  });
  world({ ...IDL_FEATURES, m3: true });
  await withServer(async (call) => assert.equal((await call("GET", "/api/lords/morrowgrim/first")).status, 503));
});

test("a writ kill's regalia and lordstone mint (kinds 5 and 6); a seized one never reaches the record", async () => {
  const features = { ...IDL_FEATURES, coreAsset: true, m3: true };
  const fake = new FakeChain({ features });
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const registry = new Registry(openDatabase(":memory:"), Date.now);
  const service = new CharacterService(fake, { registry });
  const owner = Keypair.generate().publicKey;
  const asset = Keypair.generate().publicKey;
  const address = characterAddress(fake.programId, asset);
  const lock = (id: string) => fake.write("Character", address, { ...(fake.read("Character", address) ?? zeroAccount("Character")), asset, owner, state: 3, level: 1, descent_id: descentIdOf(id) });
  lock("a000000000000001");
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner), { ...zeroAccount("WalletRecord"), wallet: owner, living: asset });
  fake.airdrop(purseAddress(fake.programId, owner), 30_000_000n);
  const run = (id: string, seized: boolean): RunForChain => ({
    runId: id, ranks: false, practice: false, rift: 1,
    players: [{ slot: 0, character: asset.toBase58(), wallet: owner.toBase58() }],
    outcome: "clear", ticks: 900, clearTick: 750, deaths: 0, inputHash: HASH, stateHash: "cd".repeat(32),
    delvers: [{ slot: 0, asset: asset.toBase58(), xpGained: 0, level: 1, firstKills: [], essences: [], alive: true, death: null }],
    items: [
      { id: "grimlight", asset: null, from: -1, holder: 0, index: 0, taken: -1, seized },
      { id: "lordstone", asset: null, from: -1, holder: 0, index: 1, taken: -1, seized },
    ],
  });
  await service.onRunVerified(run("a000000000000001", false));
  for (const [i, kind] of [[0, "regalia"], [1, "lordstone"]] as const) {
    const item = itemAddress(fake.programId, asset, 1, i);
    assert.ok(fake.coreAsset(item)?.owner.equals(owner), `the writ kill's ${kind} is minted to the wallet`);
    assert.deepEqual([registry.get(item.toBase58())?.kind, registry.get(item.toBase58())?.state], [kind, "free"]);
  }
  lock("a000000000000002");
  await service.onRunVerified(run("a000000000000002", true));
  assert.equal(fake.coreAsset(itemAddress(fake.programId, asset, 2, 0)), null, "a seized regalia is never minted");
  assert.equal(fake.coreAsset(itemAddress(fake.programId, asset, 2, 1)), null, "a seized lordstone is never minted");
});

test("the M4 rifts' pools join the series' launch kinds only with NOONFALL_POOL_SERIES_M4", () => {
  assert.deepEqual(launchKinds(false).map(kindId), LAUNCH.map(kindId));
  const m4 = launchKinds(true).map(kindId);
  assert.deepEqual(m4, [...LAUNCH, ...M4_KINDS].map(kindId));
  assert.deepEqual(M4_KINDS.map((k) => [k.rift, k.band]), [[3, 1], [4, 1], [5, 1], [6, 2]], "Sanguine Bastion, the Verdigris Shaft, the Iron Barrow at band I; the Duke's Bastion at band II");
  assert.ok(LAUNCH.some((k) => k.rift === 1 && k.band === 1), "the Rimehollow's band I pool is a launch kind already");
});
