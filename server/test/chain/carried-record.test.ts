import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { Keypair, Transaction } from "@solana/web3.js";
import { cityTest, character, type CityTest } from "../city/helpers.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { beginDescent, burnItem, onRunVerified, onRunVoid, ownerBurnTx, releaseItem, useChain } from "../../src/chain/hooks.ts";
import { createItemCollectionIx, recordDescentIx } from "../../src/chain/instructions.ts";
import { IDL_FEATURES, characterAddress, itemAddress, purseAddress, walletRecordAddress, zeroAccount, type Decoded } from "../../src/chain/layout.ts";
import type { RunForChain } from "../../src/chain/characters.ts";

const features = { ...IDL_FEATURES, coreAsset: true, m3: true };
const id = "0100000000000000";
let city: CityTest | undefined;
afterEach(async () => {
  useChain(undefined);
  await city?.close();
  city = undefined;
});

async function setup(count = 1) {
  city = await cityTest();
  const fake = new FakeChain({ features });
  useChain(fake, { registry: city.app.city.registry });
  const owner = Keypair.generate();
  const asset = Keypair.generate().publicKey;
  const char = characterAddress(fake.programId, asset);
  const wallet = owner.publicKey.toBase58();
  const name = asset.toBase58();
  city.characters.set(name, character(name, wallet));
  fake.write("Character", char, { ...zeroAccount("Character"), asset, owner: owner.publicKey,
    state: 3, level: 1, race: 1, class: 1, descent_id: 1n });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner.publicKey), {
    ...zeroAccount("WalletRecord"), wallet: owner.publicKey, living: asset,
  });
  fake.airdrop(purseAddress(fake.programId, owner.publicKey), 100_000_000n);
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const item = { kind: 1, number: 40, pattern: 2, tier: 2 };
  const entries = Array.from({ length: count }, () => ({ action: 1, item, name: "Mail body II", descents: 0, place: 0 }));
  const record: Decoded = { descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1,
    first_kills: [], essences: [], bell_id: 0, floor: 1, portals: 0, curses: 0, rifts: Buffer.alloc(0), death: null, items: entries };
  await fake.send([recordDescentIx(fake.programId, fake.authority, asset, owner.publicKey, record, undefined, features)]);
  const items = Array.from({ length: count }, (_, i) => itemAddress(fake.programId, asset, 1, i).toBase58());
  const registry = city.app.city.registry;
  for (const address of items) registry.add({ key: address, asset: true, kind: "equipment", id: "body",
    pattern: "mail", tier: 2, number: 40, wear: 50, durability: 50, state: "free", character: name,
    wallet, extra: {}, origin: { character: name, descent: 1 } }, "minted");
  const row = await city.app.city.row(name);
  assert.ok(row);
  row.pack.push(...items.map((address) => ({ asset: address })));
  city.app.city.store.save(row);
  const sheets = await beginDescent({ runId: id, rift: 1, characters: [name] });
  const sheetItems = sheets[0].items as { asset?: string }[];
  const run: RunForChain = { runId: id, ranks: false, practice: false, rift: 1,
    players: [{ slot: 0, character: name, wallet }], sheets, outcome: "clear", ticks: 100,
    clearTick: 0, deaths: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32),
    delvers: [{ slot: 0, asset: name, alive: true, xpGained: 0, level: 1, firstKills: [], essences: [], death: null }],
    items: items.map((address) => ({ id: "body", asset: address, from: 0,
      index: sheetItems.findIndex((entry) => entry.asset === address), holder: 0, taken: -1, wear: 40 })) };
  return { fake, owner, asset, char, wallet, name, registry, items, sheets, run };
}

test("next sheet reads city assets and lock names and freezes them in sheet order", async () => {
  const w = await setup(2);
  const listed = (w.sheets[0].items as { asset?: string }[]).flatMap((item) => item.asset ? [item.asset] : []);
  assert.deepEqual(listed, w.items.slice().sort());
  const lock = w.fake.history.findLast((entry) => entry.instructions.includes("begin_descent"))!;
  for (const address of listed) assert.ok(lock.accounts?.includes(address));
  assert.ok(listed.every((address) => w.registry.get(address)?.state === "carried"));
  assert.ok(listed.every((address) => w.fake.coreAsset(new (w.asset.constructor as typeof import("@solana/web3.js").PublicKey)(address))?.frozen));
});

test("living carrier thaws; final break and lost items burn", async (t) => {
  for (const mode of ["thaw", "break", "lost"] as const) await t.test(mode, async () => {
    const w = await setup();
    const out = (w.run.items as Decoded[])[0];
    if (mode === "break") { w.registry.update(w.items[0], { repairs: 3 }, "repair"); out.wear = 0; }
    if (mode === "lost") out.holder = -1;
    await onRunVerified(w.run);
    assert.equal(w.registry.get(w.items[0])?.state, mode === "thaw" ? "free" : "burnt");
    const core = w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, 0));
    if (mode === "thaw") assert.equal(core?.frozen, false);
    else assert.equal(core, null);
    await city?.close(); city = undefined; useChain(undefined);
  });
});

test("a fallen carrier's recovered item goes to the Guild then can be released", async () => {
  const w = await setup();
  const mate = Keypair.generate().publicKey;
  Object.assign((w.run.delvers as Decoded[])[0], { alive: false, death: { tick: 20, cause: "unknown" } });
  Object.assign((w.run.items as Decoded[])[0], { holder: 1, taken: 1 });
  await onRunVerified(w.run);
  assert.equal(w.registry.get(w.items[0])?.state, "guild");
  const address = itemAddress(w.fake.programId, w.asset, 1, 0);
  assert.equal(w.fake.coreAsset(address)?.frozen, true);
  await releaseItem(w.items[0], mate.toBase58());
  assert.ok(w.fake.coreAsset(address)?.owner.equals(mate));
  assert.equal(w.fake.coreAsset(address)?.frozen, false);
});

test("a sealed-rift death sends the item to Guild custody", async () => {
  const w = await setup();
  const sealed = [...(await import("../../src/chain/catalogue.ts")).catalogue().rifts.values()].find((rift) => rift.kind === "sealed");
  assert.ok(sealed);
  w.run.rift = sealed.number;
  Object.assign((w.run.delvers as Decoded[])[0], { alive: false, death: { tick: 20, cause: "unknown" } });
  Object.assign((w.run.items as Decoded[])[0], { holder: -1, taken: -1 });
  await onRunVerified(w.run);
  assert.equal(w.registry.get(w.items[0])?.state, "guild");
  assert.equal(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, 0))?.frozen, true);
});

test("a carried entry precedes a new find", async () => {
  const w = await setup();
  w.run.items!.push({ id: "rimeseal_ring", asset: null, from: -1, index: 0, holder: 0, taken: -1 });
  await onRunVerified(w.run);
  assert.equal(w.registry.get(w.items[0])?.state, "free");
  const find = itemAddress(w.fake.programId, w.asset, 2, 1);
  assert.ok(w.fake.coreAsset(find)?.owner.equals(w.owner.publicKey));
  assert.equal(w.registry.get(find.toBase58())?.state, "free");
});

test("void uses the stored sheet order after a service restart and frees registry rows", async () => {
  const w = await setup(2);
  useChain(w.fake, { registry: w.registry });
  await onRunVoid({ runId: id, practice: false, players: [{ slot: 0, character: w.name }], rift: 1 });
  assert.ok(w.items.every((address) => w.registry.get(address)?.state === "free"));
  assert.ok(w.items.every((_, i) => w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, i))?.frozen === false));
});

test("owner burn returns a co-signed transaction; forfeit hook burns Guild custody", async () => {
  const w = await setup(2);
  await onRunVoid({ runId: id, practice: false, players: [{ slot: 0, character: w.name }], rift: 1 });
  const encoded = await ownerBurnTx(w.wallet, w.items[0], "salvage");
  const tx = Transaction.from(Buffer.from(encoded, "base64"));
  tx.partialSign(w.owner);
  await w.fake.sendRaw(tx.serialize());
  assert.equal(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, 0)), null);
  const row = city!.app.city.store.get(w.name)!;
  row.pack = [{ asset: w.items[1] }];
  city!.app.city.store.save(row);
  const next = "0200000000000000";
  const sheets = await beginDescent({ runId: next, rift: 1, characters: [w.name] });
  const run = { ...w.run, runId: next, sheets, delvers: [{ ...(w.run.delvers![0] as Decoded), alive: false, death: { tick: 20, cause: "unknown" } }],
    items: [{ id: "body", asset: w.items[1], from: 0, index: 0, holder: 1, taken: 1, wear: 10 }] };
  await onRunVerified(run);
  await burnItem(w.items[1], w.wallet);
  assert.equal(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, 1)), null);
});

test("an explicit settlement release transfers a recovered item after its record", async () => {
  const w = await setup();
  const mate = Keypair.generate().publicKey;
  Object.assign((w.run.delvers as Decoded[])[0], { alive: false, death: { tick: 20, cause: "unknown" } });
  Object.assign((w.run.items as Decoded[])[0], { holder: 1, taken: 1 });
  w.run.actions = { [w.name]: [{ action: 4, releaseTo: mate.toBase58() }] };
  await onRunVerified(w.run);
  const address = itemAddress(w.fake.programId, w.asset, 1, 0);
  assert.ok(w.fake.coreAsset(address)?.owner.equals(mate));
  assert.equal(w.fake.coreAsset(address)?.frozen, false);
  assert.equal(w.registry.get(w.items[0])?.state, "free");
  assert.equal(w.registry.get(w.items[0])?.wallet, mate.toBase58());
});

test("ownerBurnTx signs an Assay House sale as reason three", async () => {
  const w = await setup();
  await onRunVoid({ runId: id, practice: false, players: [{ slot: 0, character: w.name }], rift: 1 });
  const encoded = await ownerBurnTx(w.wallet, w.items[0], "assay");
  const tx = Transaction.from(Buffer.from(encoded, "base64"));
  tx.partialSign(w.owner);
  await w.fake.sendRaw(tx.serialize());
  assert.equal(w.fake.coreAsset(itemAddress(w.fake.programId, w.asset, 1, 0)), null);
});
