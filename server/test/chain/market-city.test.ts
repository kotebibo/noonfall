import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { Keypair, Transaction } from "@solana/web3.js";
import * as hooks from "../../src/chain/hooks.ts";
import { decodeCoreAsset } from "../../src/chain/adapter.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { createItemCollectionIx, recordDescentIx } from "../../src/chain/instructions.ts";
import { marketListingId } from "../../src/chain/market.ts";
import { characterAddress, IDL_FEATURES, itemAddress, purseAddress, walletRecordAddress, zeroAccount } from "../../src/chain/layout.ts";
import { resetCityHooks } from "../../src/city/hooks.ts";
import { createApp } from "../../src/index.ts";
import { tempDir } from "../net/helpers.ts";

const features = { ...IDL_FEATURES, m3: true, coreAsset: true };
async function setup() {
  const fake = new FakeChain({ features });
  const owner = Keypair.generate();
  const character = Keypair.generate().publicKey;
  const account = characterAddress(fake.programId, character);
  fake.airdrop(owner.publicKey, 100_000_000n);
  fake.write("Character", account, { ...zeroAccount("Character"), asset: character, owner: owner.publicKey, state: 3, level: 1, descent_id: 1n });
  fake.write("WalletRecord", walletRecordAddress(fake.programId, owner.publicKey), { ...zeroAccount("WalletRecord"), wallet: owner.publicKey, living: character });
  fake.airdrop(purseAddress(fake.programId, owner.publicKey), 100_000_000n);
  await fake.send([createItemCollectionIx(fake.programId, fake.authority)]);
  const record = { descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 1, first_kills: [], essences: [], bell_id: 0, floor: 1, portals: 0, curses: 0, rifts: Buffer.alloc(0), death: null,
    items: [{ action: 1, item: { kind: 1, number: 42, pattern: 3, tier: 2 }, descents: 0, place: 0, name: "Find" }] };
  await fake.send([recordDescentIx(fake.programId, fake.authority, character, owner.publicKey, record, undefined, features)]);
  const asset = itemAddress(fake.programId, character, 1, 0).toBase58();
  hooks.useChain(fake);
  return { fake, owner, character: character.toBase58(), asset };
}
type World = Awaited<ReturnType<typeof setup>>;
async function list(w: World, id: string) {
  const encoded = await hooks.listItemTx(w.owner.publicKey.toBase58(), w.asset, w.character, 100, id);
  const tx = Transaction.from(Buffer.from(encoded, "base64"));
  assert.ok(tx.signatures.find((s) => s.publicKey.equals(w.fake.authority))?.signature);
  tx.partialSign(w.owner);
  return w.fake.sendRaw(tx.serialize());
}

test("market hooks list, settle idempotently, report states and observe a burn", async () => {
  const w = await setup(); const owner = w.owner.publicKey.toBase58(); const buyer = Keypair.generate();
  assert.deepEqual(await hooks.itemState(w.asset), { owner, listed: false });
  await list(w, "00ab0123456789ef");
  assert.deepEqual(await hooks.itemState(w.asset), { owner, listed: true });
  const sig = await hooks.settleSale(w.asset, buyer.publicKey.toBase58(), "00ab0123456789ef");
  const count = w.fake.history.length;
  assert.equal(await hooks.settleSale(w.asset, buyer.publicKey.toBase58(), "00ab0123456789ef"), sig);
  assert.equal(w.fake.history.length, count);
  assert.deepEqual(await hooks.itemState(w.asset), { owner: buyer.publicKey.toBase58(), listed: false });
  const burn = Transaction.from(Buffer.from(await hooks.ownerBurnTx(buyer.publicKey.toBase58(), w.asset, "salvage"), "base64"));
  burn.partialSign(buyer); await w.fake.sendRaw(burn.serialize());
  assert.equal(await hooks.itemState(w.asset), null);
});

test("delist is idempotent and serialises concurrent retries", async () => {
  const w = await setup(); await list(w, "42");
  const [a, b] = await Promise.all([hooks.delist(w.asset), hooks.delist(w.asset)]);
  assert.equal(a, b);
  const count = w.fake.history.length;
  assert.equal(await hooks.delist(w.asset), a);
  assert.equal(w.fake.history.length, count);
  assert.deepEqual(await hooks.itemState(w.asset), { owner: w.owner.publicKey.toBase58(), listed: false });
});

test("listing id mapping and unsupported builds", async () => {
  assert.equal(marketListingId("123"), 123n);
  assert.equal(marketListingId("12ab"), createHash("sha256").update("12ab").digest().readBigUInt64LE());
  for (const f of [{ ...features, m3: false }, { ...features, coreAsset: false }]) {
    hooks.useChain(new FakeChain({ features: f }));
    for (const call of [() => hooks.listItemTx("x", "x", "x", 1, "1"), () => hooks.settleSale("x", "x", "1"), () => hooks.delist("x"), () => hooks.itemState("x")]) {
      await assert.rejects(call(), (err: { status?: number }) => err.status === 409);
    }
  }
});

test("Core AssetV1 summary decodes owner and permanent freeze plugin", () => {
  const owner = Keypair.generate().publicKey;
  // Asset header, collection authority, empty name and URI, no sequence, plugin header.
  const base = Buffer.concat([Buffer.from([1]), owner.toBuffer(), Buffer.from([2]), Buffer.alloc(32), Buffer.alloc(8), Buffer.from([0])]);
  const header = Buffer.alloc(9); header[0] = 3;
  const plugin = Buffer.from([5, 1]);
  const registry = Buffer.alloc(1 + 4 + 1 + 1 + 8 + 4);
  registry[0] = 4; registry.writeUInt32LE(1, 1); registry[5] = 5; registry[6] = 2;
  registry.writeBigUInt64LE(BigInt(base.length + header.length), 7);
  header.writeBigUInt64LE(BigInt(base.length + header.length + plugin.length), 1);
  const bytes = Buffer.concat([base, header, plugin, registry]);
  assert.deepEqual(decodeCoreAsset(bytes), { owner, frozen: true });
  bytes[base.length + header.length + 1] = 0;
  assert.deepEqual(decodeCoreAsset(bytes), { owner, frozen: false });
});

test("city settling recovery completes landed and unsent sales, and reverses a delisted sale", async (t) => {
  for (const mode of ["landed", "unsent", "delisted"] as const) await t.test(mode, async () => {
    const w = await setup(); resetCityHooks();
    const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0 });
    await new Promise<void>((resolve) => app.server.listen(0, "127.0.0.1", resolve));
    try {
      const buyerWallet = Keypair.generate().publicKey.toBase58();
      const buyer = Keypair.generate().publicKey.toBase58();
      const seller = w.character;
      const id = "abc123def456abcd";
      await list(w, id);
      app.city.registry.add({ key: w.asset, asset: true, kind: "equipment", id: "body", pattern: "mail", tier: 2, number: 42, wear: 50, durability: 50, state: "listed", character: seller, wallet: w.owner.publicKey.toBase58(), extra: {}, origin: {} }, "test");
      app.ledger.write({ asset: buyer, delta: 100, name: "drop", key: `fund:${id}`, ref: "test" });
      app.ledger.write({ asset: buyer, delta: -100, name: "sale", key: `sale:${id}:buyer`, ref: id });
      app.city.db.prepare("INSERT INTO market_listings (listing, seller, seller_wallet, kind, item, id, count, tier, price, fee, state, buyer, buyer_wallet, listed_bell, expires_bell, made) VALUES (?, ?, ?, 'asset', ?, 'body', 1, 2, 100, 5, 'settling', ?, ?, 0, 336, 0)")
        .run(id, seller, w.owner.publicKey.toBase58(), w.asset, buyer, buyerWallet);
      if (mode === "landed") await hooks.settleSale(w.asset, buyerWallet, id);
      if (mode === "delisted") await hooks.delist(w.asset);
      const before = w.fake.history.length;
      await app.city.market!.settle(id);
      assert.equal(app.city.market!.get(id)?.state, mode === "delisted" ? "closed" : "sold");
      assert.equal(w.fake.history.length - before, mode === "unsent" ? 1 : 0);
      assert.equal(app.ledger.balance(buyer).balance, mode === "delisted" ? 100 : 0);
      assert.equal(app.ledger.balance(seller).balance, mode === "delisted" ? 0 : 95);
      assert.equal((await hooks.itemState(w.asset))?.owner, mode === "delisted" ? w.owner.publicKey.toBase58() : buyerWallet);
      await app.city.market!.settle(id);
      assert.equal(app.ledger.balance(seller).balance, mode === "delisted" ? 0 : 95);
    } finally { await app.close(); hooks.useChain(undefined); }
  });
});
