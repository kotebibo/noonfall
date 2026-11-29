import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { Keypair, PublicKey, Transaction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { buildInstruction, instructionsFor, nameHeirIx, rollCharacterIx } from "../../src/chain/instructions.ts";
import { IDL_FEATURES, accountDiscriminator, characterAddress, lineageAddress, walletRecordAddress } from "../../src/chain/layout.ts";
import { character, funded, patch, signAndSend, signIn, withServer, world } from "./helpers.ts";

const heirWorld = () => world({ ...IDL_FEATURES, m3: true });

test("the character view reads an heir and parent from the v2 layout and Lineage", async () => {
  const w = heirWorld();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  const heir = Keypair.generate().publicKey;
  const parent = Keypair.generate().publicKey;
  const address = characterAddress(w.fake.programId, new PublicKey(asset));
  const originalGet = w.fake.getAccount.bind(w.fake);
  const originalScan = w.fake.programAccounts.bind(w.fake);
  w.fake.getAccount = async (key) => {
    const data = await originalGet(key);
    if (!key.equals(address) || !data) return data;
    const v2 = Buffer.alloc(600);
    data.copy(v2);
    heir.toBuffer().copy(v2, 408);
    v2[440] = 2;
    return v2;
  };
  w.fake.programAccounts = async (size, filters) => {
    if (size !== 74) return originalScan(size, filters);
    const data = Buffer.alloc(74);
    accountDiscriminator("Lineage").copy(data);
    data[8] = 1;
    parent.toBuffer().copy(data, 9);
    new PublicKey(asset).toBuffer().copy(data, 41);
    return [{ address: Keypair.generate().publicKey, data }];
  };
  const view = await w.svc.view(asset);
  assert.equal(view.heir, heir.toBase58());
  assert.equal(view.parent, parent.toBase58());
});

test("a v1 character defaults its heir to its owner and has no parent", async () => {
  const w = heirWorld();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  const view = await w.svc.view(asset);
  assert.equal(view.heir, owner.publicKey.toBase58());
  assert.equal(view.parent, null);
  const named = Keypair.generate().publicKey;
  patch(w.fake, asset, { reserved: named.toBuffer() });
  assert.equal((await w.svc.view(asset)).heir, named.toBase58());
});

test("a build before M3 never reads the reserved bytes as the heir (they hold the Membership in a descent)", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  patch(w.fake, asset, { reserved: Keypair.generate().publicKey.toBuffer() });
  const view = await w.svc.view(asset);
  assert.equal(view.heir, owner.publicKey.toBase58());
  assert.equal(view.parent, null);
});

test("the heir route authenticates the owner, applies refusals and builds an idempotent transaction", async () => {
  const w = heirWorld();
  const owner = funded(w.fake);
  const stranger = funded(w.fake);
  const asset = await character(w, owner);
  await withServer(async (call) => {
    const ownerSession = (await call("POST", "/api/session", signIn(owner))).body.session;
    const otherSession = (await call("POST", "/api/session", signIn(stranger))).body.session;
    const headers = { authorization: `Bearer ${ownerSession}` };
    const path = `/api/characters/${asset}/heir`;
    assert.equal((await call("POST", path, { heir: owner.publicKey.toBase58() })).status, 401);
    assert.equal((await call("POST", path, { heir: owner.publicKey.toBase58() }, { authorization: `Bearer ${otherSession}` })).status, 403);
    const wrong = await call("POST", path, { heir: stranger.publicKey.toBase58() }, headers);
    assert.equal(wrong.status, 403);
    assert.equal(wrong.body.error, "heir_wallet");
    const answer = await call("POST", path, { heir: owner.publicKey.toBase58() }, headers);
    assert.equal(answer.status, 200);
    await signAndSend(w.fake, answer.body.transaction, owner);
    const before = await w.fake.getAccount(characterAddress(w.fake.programId, new PublicKey(asset)));
    const retry = await call("POST", path, { heir: owner.publicKey.toBase58() }, headers);
    await signAndSend(w.fake, retry.body.transaction, owner);
    assert.deepEqual(await w.fake.getAccount(characterAddress(w.fake.programId, new PublicKey(asset))), before);
    patch(w.fake, asset, { state: 3 });
    assert.equal((await call("POST", path, { heir: owner.publicKey.toBase58() }, headers)).status, 409);
    patch(w.fake, asset, { state: 4 });
    assert.equal((await call("POST", path, { heir: owner.publicKey.toBase58() }, headers)).status, 409);
  });
});

test("the next roll links the dead parent and exposes it in the view", async () => {
  const w = heirWorld();
  const owner = funded(w.fake);
  const parent = await character(w, owner);
  patch(w.fake, parent, { state: 4, died_slot: 123n });
  const recordAddress = walletRecordAddress(w.fake.programId, owner.publicKey);
  w.fake.write("WalletRecord", recordAddress, { ...w.fake.read("WalletRecord", recordAddress), living: PublicKey.default });
  assert.equal((await w.svc.view(parent)).heir, owner.publicKey.toBase58());
  const roll = await w.svc.rollTransaction(owner.publicKey.toBase58());
  const ix = Transaction.from(Buffer.from(roll.transaction, "base64")).instructions[0];
  const lineage = lineageAddress(w.fake.programId, new PublicKey(parent));
  assert.ok(ix.keys.some((k) => k.pubkey.equals(characterAddress(w.fake.programId, new PublicKey(parent)))));
  assert.ok(ix.keys.some((k) => k.pubkey.equals(lineage)));
  await signAndSend(w.fake, roll.transaction, owner);
  const data = await w.fake.getAccount(lineage);
  assert.equal(data?.length, 74);
  assert.equal(data?.[8], 1);
  assert.equal((await w.svc.view(roll.asset)).parent, parent);
});

test("a waiting wallet takes the earliest death, then the lowest character index", async () => {
  const w = heirWorld();
  const heir = funded(w.fake);
  const firstOwner = funded(w.fake);
  const secondOwner = funded(w.fake);
  const first = await character(w, firstOwner);
  const second = await character(w, secondOwner);
  patch(w.fake, first, { state: 4, died_slot: 30n, index: 1, reserved: heir.publicKey.toBuffer() });
  patch(w.fake, second, { state: 4, died_slot: 20n, index: 2, reserved: heir.publicKey.toBuffer() });
  const selected = await w.svc.rollTransaction(heir.publicKey.toBase58());
  let keys = Transaction.from(Buffer.from(selected.transaction, "base64")).instructions[0].keys;
  assert.ok(keys.some((key) => key.pubkey.equals(lineageAddress(w.fake.programId, new PublicKey(second)))));
  patch(w.fake, first, { died_slot: 20n });
  const tied = await w.svc.rollTransaction(heir.publicKey.toBase58());
  keys = Transaction.from(Buffer.from(tied.transaction, "base64")).instructions[0].keys;
  assert.ok(keys.some((key) => key.pubkey.equals(lineageAddress(w.fake.programId, new PublicKey(first)))));
});

test("the fake enforces parent, heir and character state checks", async () => {
  const w = heirWorld();
  const owner = funded(w.fake);
  const other = funded(w.fake);
  const parent = await character(w, owner);
  const parentKey = new PublicKey(parent);
  const send = async (signer: Keypair, ix: ReturnType<typeof nameHeirIx>) => {
    const tx = new Transaction({ feePayer: signer.publicKey, recentBlockhash: await w.fake.recentBlockhash() }).add(ix);
    tx.sign(signer);
    return w.fake.sendRaw(tx.serialize());
  };
  const roll = (wallet: Keypair) => rollCharacterIx(w.fake.programId, wallet.publicKey, 0, w.fake.features, parentKey).ix;
  await assert.rejects(send(other, roll(other)), (err) => isProgramError(err, "NotDead"));
  patch(w.fake, parent, { state: 4 });
  await assert.rejects(send(other, roll(other)), (err) => isProgramError(err, "NotHeir"));
  await assert.rejects(send(owner, nameHeirIx(w.fake.programId, owner.publicKey, parentKey, owner.publicKey)), (err) => isProgramError(err, "NotAlive"));
  patch(w.fake, parent, { state: 3 });
  await assert.rejects(send(owner, nameHeirIx(w.fake.programId, owner.publicKey, parentKey, owner.publicKey)), (err) => isProgramError(err, "InDescent"));
  patch(w.fake, parent, { state: 4, reserved: other.publicKey.toBuffer() });
  await send(other, roll(other));
  const otherRecord = walletRecordAddress(w.fake.programId, other.publicKey);
  w.fake.write("WalletRecord", otherRecord, { ...w.fake.read("WalletRecord", otherRecord), living: PublicKey.default });
  const second = rollCharacterIx(w.fake.programId, other.publicKey, 1, w.fake.features, parentKey).ix;
  await assert.rejects(send(other, second), /already in use/);
});

const vectorPath = new URL("../../../docs/vectors/chain/heirs.json", import.meta.url);
test("heirs chain vectors", { skip: !existsSync(vectorPath) && "the chain lane has not committed heirs.json" }, async (t) => {
  const vectors = JSON.parse(readFileSync(vectorPath, "utf8"));
  for (const row of vectors.cases) {
    await t.test(row.name, { skip: row.fakeSkip || false }, async () => {
      const keys = new Map<string, Keypair>();
      for (const name of row.keys as string[]) {
        const seed = createHash("sha256").update(`noonfall-vector:${name}`).digest();
        keys.set(name, Keypair.fromSeed(seed));
      }
      const signers = (row.signers as string[]).map((name) => {
        const signer = keys.get(name);
        assert.ok(signer, `unknown signer ${name}`);
        return signer;
      });
      assert.ok(signers.length > 0, "a transaction needs a payer");
      const programId = new PublicKey(vectors.program);
      const fake = FakeChain.fromState({
        slot: row.clock.slot,
        clock: row.clock.unixTimestamp,
        authority: Array.from((keys.get("authority") ?? signers[0]).secretKey),
        accounts: Object.entries(row.before as Record<string, { owner: string; lamports: number; data: string }>).map(([address, account]) => ({
          address,
          owner: account.owner,
          lamports: String(account.lamports),
          data: Buffer.from(account.data, "hex").toString("base64"),
        })),
        signatures: [],
        features: vectors.build,
      }, { programId });
      const defs = instructionsFor(vectors.build);
      const tx = new Transaction({ feePayer: signers[0].publicKey, recentBlockhash: await fake.recentBlockhash() });
      for (const instruction of row.tx) {
        const def = defs[instruction.ix];
        assert.ok(def, `unknown instruction ${instruction.ix}`);
        const accounts = Object.fromEntries(Object.entries(instruction.accounts as Record<string, string | null>).map(([name, value]) => [name, value ? new PublicKey(value) : undefined]));
        const args = { ...instruction.args };
        for (const field of def.args) {
          if (field.type === "pubkey") args[field.name] = new PublicKey(args[field.name]);
          if (field.type === "u64" || field.type === "i64") args[field.name] = BigInt(args[field.name]);
        }
        tx.add(buildInstruction(programId, def, accounts, args, vectors.build));
      }
      tx.sign(...signers);
      if (row.expect.error) {
        await assert.rejects(fake.sendRaw(tx.serialize()), (err: unknown) => {
          assert.ok(isProgramError(err, row.expect.error));
          assert.equal((err as { code: number }).code, row.expect.code);
          return true;
        });
        return;
      }
      await fake.sendRaw(tx.serialize());
      const after = fake.exportState().accounts;
      for (const [address, expected] of Object.entries(row.expect.after as Record<string, { lamports: number; data: string } | null>)) {
        const actual = after.find((account) => account.address === address);
        if (expected === null) {
          assert.equal(actual, undefined, address);
        } else {
          assert.ok(actual, address);
          assert.equal(actual.lamports, String(expected.lamports), address);
          assert.equal(Buffer.from(actual.data, "base64").toString("hex"), expected.data, address);
        }
      }
      for (const [address, original] of Object.entries(row.before as Record<string, { owner: string; lamports: number; data: string }>)) {
        if (address in row.expect.after) continue;
        const actual = after.find((account) => account.address === address);
        assert.ok(actual, address);
        assert.equal(actual.owner, original.owner, address);
        assert.equal(actual.lamports, String(original.lamports), address);
        assert.equal(Buffer.from(actual.data, "base64").toString("hex"), original.data, address);
      }
      assert.deepEqual(row.expect.core ?? {}, row.core ?? {}, "the fake does not change Core assets");
      assert.deepEqual(fake.history.at(-1)?.events ?? [], row.expect.events ?? []);
    });
  }
});
