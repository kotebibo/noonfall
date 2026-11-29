import assert from "node:assert/strict";
import { test } from "node:test";
import { Keypair } from "@solana/web3.js";
import { openDatabase } from "../../src/db/db.ts";
import { Registry } from "../../src/city/registry.ts";
import { ChainTxError } from "../../src/chain/adapter.ts";
import { itemName } from "../../src/city/items.ts";
import { CharacterService, type RunForChain } from "../../src/chain/characters.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { createItemCollectionIx, decodeInstruction } from "../../src/chain/instructions.ts";
import { IDL_FEATURES, characterAddress, descentIdOf, errorCode, itemAddress, purseAddress, walletRecordAddress, zeroAccount } from "../../src/chain/layout.ts";
import { ensureItemCollection } from "../../scripts/item-collection.ts";

const features = { ...IDL_FEATURES, coreAsset: true, m3: true };
const finds = [
  { id: "body", pattern: "mail", tier: 2, asset: null, from: -1, holder: 0, index: 0, taken: -1 },
  { id: "rimeseal_ring", asset: null, from: -1, holder: 0, index: 1, taken: -1 },
];
async function setup(amount: bigint) {
  const fake = new FakeChain({ features });
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const registry = new Registry(openDatabase(":memory:"), Date.now);
  const service = new CharacterService(fake, { registry });
  const owner = Keypair.generate().publicKey;
  const asset = Keypair.generate().publicKey;
  const address = characterAddress(fake.programId, asset);
  const id = "a000000000000001";
  fake.write("Character", address, { ...zeroAccount("Character"), asset, owner, state: 3, level: 1, descent_id: descentIdOf(id) });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner), { ...zeroAccount("WalletRecord"), wallet: owner, living: asset });
  fake.airdrop(purseAddress(fake.programId, owner), amount);
  const run: RunForChain = { runId: id, ranks: true, practice: false, rift: 1,
    players: [{ slot: 0, character: asset.toBase58(), wallet: owner.toBase58() }],
    outcome: "clear", ticks: 900, clearTick: 750, deaths: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32),
    delvers: [{ slot: 0, asset: asset.toBase58(), xpGained: 0, level: 1, firstKills: [], essences: [], alive: true, death: null }], items: finds };
  return { fake, registry, service, owner, asset, address, run };
}
function lock(w: Awaited<ReturnType<typeof setup>>, id: string) {
  const c = w.fake.read("Character", w.address)!;
  w.fake.write("Character", w.address, { ...c, state: 3, descent_id: descentIdOf(id) });
}

test("verified finds mint once, and a retry sends nothing", async () => {
  const w = await setup(30_000_000n);
  await w.service.onRunVerified(w.run);
  assert.equal(w.fake.history.at(-1)?.instructions.filter((i) => i === "record_descent").length, 1);
  for (let i = 0; i < 2; i++) {
    const address = itemAddress(w.fake.programId, w.asset, 1, i);
    assert.ok(w.fake.coreAsset(address)?.owner.equals(w.owner));
    assert.equal(w.registry.get(address.toBase58())?.state, "free");
  }
  const before = w.fake.exportState();
  assert.deepEqual(await w.service.onRunVerified(w.run), []);
  assert.deepEqual(w.fake.exportState(), before);
});

test("short purse owes both, then the next record mints both owed finds", async () => {
  const w = await setup(1_000_000n);
  await w.service.onRunVerified(w.run);
  const rows = w.registry.where("wallet", w.owner.toBase58(), ["owed"]);
  assert.equal(rows.length, 2);
  w.fake.airdrop(purseAddress(w.fake.programId, w.owner), 30_000_000n);
  const next = { ...w.run, runId: "a000000000000002", items: [] };
  lock(w, next.runId);
  let actions: number[] = [];
  const send = w.fake.send.bind(w.fake);
  w.fake.send = async (ixs, options) => {
    actions = decodeInstruction(ixs[0].data, features)!.args.record.items.map((i: { action: number }) => i.action);
    return send(ixs, options);
  };
  await w.service.onRunVerified(next);
  assert.deepEqual(actions, [6, 6]);
  for (const row of rows) assert.equal(w.registry.get(row.key)?.state, "free");
  assert.deepEqual(await w.service.onRunVerified(next), []);
});

test("overflow is owed at its deterministic place and death carries no finds", async () => {
  const w = await setup(100_000_000n);
  w.run.items = Array.from({ length: 9 }, (_, index) => ({ ...finds[0], index }));
  let itemCount = 0;
  const send = w.fake.send.bind(w.fake);
  w.fake.send = async (ixs, options) => {
    itemCount = decodeInstruction(ixs[0].data, features)!.args.record.items.length;
    return send(ixs, options);
  };
  await w.service.onRunVerified(w.run);
  assert.equal(itemCount, 8);
  const overflow = itemAddress(w.fake.programId, w.asset, 1, 8).toBase58();
  assert.equal(w.registry.get(overflow)?.state, "owed");
  assert.equal(w.registry.get(overflow)?.origin.place, 8);
  const dead = await setup(100_000_000n);
  (dead.run.delvers![0] as { alive: boolean; death: unknown }).alive = false;
  (dead.run.delvers![0] as { alive: boolean; death: unknown }).death = { tick: 10, cause: "goblin" };
  await dead.service.onRunVerified(dead.run);
  assert.equal(dead.registry.where("wallet", dead.owner.toBase58()).length, 0);
});

test("item names cover all six kinds and fit 32 UTF-8 bytes", () => {
  const examples = [
    [{ id: "body", pattern: "mail", tier: 2 }, "Mail body II"],
    [{ id: "rimeseal_ring" }, "№9311 Rimeseal Ring"],
    [{ id: "riftkey", rift: "rimehollow" }, "Riftkey of the Rimehollow"],
    [{ id: "phial", essence: "goblin", colour: "green" }, "Phial of Goblin (green)"],
    [{ id: "grimlight" }, "Grimlight, regalia of Morrowgrim"],
    [{ id: "lordstone" }, "Lordstone of the Lantern Caves"],
  ] as const;
  for (const [item, name] of examples) {
    assert.equal(itemName(item), name);
    assert.ok(Buffer.byteLength(itemName(item), "utf8") <= 32);
  }
});

test("collection deployment creates once and skips an existing collection", async () => {
  const fake = new FakeChain({ features });
  const ensure = () => ensureItemCollection(fake.programId, fake.authority,
    async (address) => (await fake.balance(address)) > 0n,
    (ix) => fake.send([ix]));
  assert.ok((await ensure()).signature);
  assert.equal((await ensure()).signature, undefined);
  assert.equal(fake.history.filter((h) => h.instructions.includes("create_item_collection")).length, 1);
});

test("settlement can hold a find and goods never enter the record", async () => {
  const w = await setup(30_000_000n);
  w.run.items = [finds[0], { ...finds[0], tier: 1 }, { id: "phial", asset: null, from: -1, holder: 0 }];
  w.run.actions = { [w.asset.toBase58()]: [{ action: 2 }] };
  await w.service.onRunVerified(w.run);
  const address = itemAddress(w.fake.programId, w.asset, 1, 0);
  assert.equal(w.fake.coreAsset(address), null);
  assert.equal(w.registry.get(address.toBase58())?.state, "owed");
  assert.equal(w.registry.where("wallet", w.owner.toBase58()).length, 1);
});

test("an owed find of another character uses that finder's account", async () => {
  const w = await setup(30_000_000n);
  const finder = Keypair.generate().publicKey;
  w.fake.write("Character", characterAddress(w.fake.programId, finder), {
    ...zeroAccount("Character"), asset: finder, owner: w.owner, state: 4, level: 1, descents: 1,
  });
  const address = itemAddress(w.fake.programId, finder, 1, 0);
  w.registry.add({ key: address.toBase58(), asset: true, kind: "equipment", id: "body", pattern: "mail",
    tier: 2, number: 40, wear: 10, durability: 10, state: "owed", character: finder.toBase58(),
    wallet: w.owner.toBase58(), extra: {}, origin: { character: finder.toBase58(), descent: 1, place: 0 },
  }, "owed");
  w.run.items = [];
  await w.service.onRunVerified(w.run);
  assert.ok(w.fake.coreAsset(address)?.owner.equals(w.owner));
  assert.equal(w.registry.get(address.toBase58())?.state, "free");
});

test("AlreadyMinted is accepted only when the character confirms the record landed", async () => {
  const w = await setup(30_000_000n);
  const send = w.fake.send.bind(w.fake);
  w.fake.send = async (ixs, options) => {
    await send(ixs, options);
    throw new ChainTxError("retry met the minted asset", errorCode("AlreadyMinted"));
  };
  assert.deepEqual(await w.service.onRunVerified(w.run), []);
  assert.equal(w.registry.where("wallet", w.owner.toBase58(), ["free"]).length, 2);

  const pending = await setup(30_000_000n);
  pending.fake.send = async () => { throw new ChainTxError("not yet recorded", errorCode("AlreadyMinted")); };
  await assert.rejects(pending.service.onRunVerified(pending.run), /AlreadyMinted/);
});

test("T-178's load script on the fake: eight finds a record fit the packet and each mint's rent comes from the purse", async () => {
  const { itemsLoad, PACKET_BYTES } = await import("../../scripts/items-load.ts");
  const r = await itemsLoad(20);
  assert.deepEqual([r.items, r.records, r.overPacket], [20, 3, 0]);
  assert.ok(r.largestTransactionBytes <= PACKET_BYTES);
  assert.ok(r.lamportsPerItem > 0 && r.purseFor["7 mints"] === r.lamportsPerItem * 7);
});
