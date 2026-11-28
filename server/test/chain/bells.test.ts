// T-067: the Bell's commitment and seed on chain (C6 as amended for M2, C12), through the hooks
// net's seed scheduler calls (commitBell, revealBell), on the fake chain running the program's
// rules. The vector is docs/vectors/bell.json (T-048): its bell seed, HMAC-SHA256 of the example
// secret, and the commitment SHA-256(bell seed).

import assert from "node:assert/strict";
import { createHash, createHmac } from "node:crypto";
import { readFileSync } from "node:fs";
import { afterEach, test } from "node:test";
import { Keypair, Transaction, type TransactionInstruction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { revealTs, ringTs } from "../../src/chain/bells.ts";
import { ChainRefusal } from "../../src/chain/characters.ts";
import { bells, commitBell, revealBell, useChain } from "../../src/chain/hooks.ts";
import { commitBellIx, revealBellIx } from "../../src/chain/instructions.ts";
import { BELL_SIZE, bellAddress, errorCode } from "../../src/chain/layout.ts";
import { funded, world } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

const VECTOR = JSON.parse(readFileSync(new URL("../../../docs/vectors/bell.json", import.meta.url), "utf8")) as {
  secret: string;
  bell: number;
  bellSeed: string;
  commitment: string;
};
const B = VECTOR.bell;
const SEED = Buffer.from(VECTOR.bellSeed, "hex");
const COMMITMENT = Buffer.from(VECTOR.commitment, "hex");

const refusedWith = (status: number, pattern: RegExp) => (err: unknown) => err instanceof ChainRefusal && err.status === status && pattern.test(err.message);

test("the vector: the bell seed is HMAC-SHA256 of the secret and its commitment is SHA-256 of the seed", () => {
  assert.deepEqual(createHmac("sha256", VECTOR.secret).update(`bell:${B}`).digest(), SEED);
  assert.deepEqual(createHash("sha256").update(SEED).digest(), COMMITMENT);
});

test("the M2 errors keep C6's numbers, 6057 to 6067 (6060 is BellSeedMismatch: 6015 already is SeedMismatch)", () => {
  assert.equal(errorCode("BellStarted"), 6057);
  assert.equal(errorCode("TooEarlyToReveal"), 6058);
  assert.equal(errorCode("AlreadyRevealed"), 6059);
  assert.equal(errorCode("BellSeedMismatch"), 6060);
  assert.equal(errorCode("StaleBell"), 6061);
  assert.equal(errorCode("PortalTwice"), 6062);
  assert.equal(errorCode("InvalidCurses"), 6063);
  assert.equal(errorCode("InvalidRift"), 6064);
  assert.equal(errorCode("RiftTooSoon"), 6065);
  assert.equal(errorCode("NeedsMigration"), 6066);
  assert.equal(errorCode("AlreadyMigrated"), 6067);
});

test("commitBell before the ring, revealBell from the next ring: the Bell account holds both, 94 bytes", async () => {
  const w = world();
  w.fake.clock = ringTs(B) - 1_800; // the ring of the Bell before: C12's latest commit time
  const authorityBefore = await w.fake.balance(w.fake.authority);
  const commit = await commitBell(B, COMMITMENT);
  assert.match(commit, /^[0-9a-f]{128}$/);
  const data = (await w.fake.getAccount(bellAddress(w.fake.programId, B)))!;
  assert.equal(data.length, BELL_SIZE);
  // The layout of C6: version 8, bell_id 9, commitment 13, seed 45, committed_ts 77, revealed_ts 85, bump 93.
  assert.equal(data[8], 1);
  assert.equal(data.readUInt32LE(9), B);
  assert.deepEqual(data.subarray(13, 45), COMMITMENT);
  assert.deepEqual(data.subarray(45, 77), Buffer.alloc(32));
  assert.equal(data.readBigInt64LE(77), BigInt(ringTs(B) - 1_800));
  assert.equal(data.readBigInt64LE(85), 0n);
  // The authority paid the rent: (128 + 94) × 6,960 = 1,545,120 lamports (C6).
  assert.equal(authorityBefore - (await w.fake.balance(w.fake.authority)), 1_545_120n);
  assert.deepEqual(await bells().onChain(B), {
    bell: B, address: bellAddress(w.fake.programId, B).toBase58(), commitment: VECTOR.commitment, revealed: false, seed: null, committedTs: ringTs(B) - 1_800, revealedTs: null,
  });

  // Too early: the seed waits for the ring of B + 1, when B's last rebuilt floor has closed.
  w.fake.clock = revealTs(B) - 1;
  await assert.rejects(revealBell(B, SEED), refusedWith(409, /TooEarlyToReveal/));
  w.fake.clock = revealTs(B);
  const reveal = await revealBell(B, SEED);
  assert.notEqual(reveal, commit);
  const after = (await bells().onChain(B))!;
  assert.equal(after.revealed, true);
  assert.equal(after.seed, VECTOR.bellSeed);
  assert.equal(after.revealedTs, revealTs(B));
  assert.deepEqual(w.fake.history.slice(-2).map((h) => h.instructions), [["commit_bell"], ["reveal_bell"]]);
});

test("both hooks are idempotent: a retry answers with the signature already on chain and sends nothing", async () => {
  const w = world();
  w.fake.clock = ringTs(B) - 600;
  const commit = await commitBell(B, COMMITMENT);
  const sent = w.fake.history.length;
  assert.equal(await commitBell(B, COMMITMENT), commit);
  // Two calls at once (a sweep and a retry) share one transaction.
  w.fake.clock = revealTs(B) + 5;
  const [a, b] = await Promise.all([revealBell(B, SEED), revealBell(B, SEED)]);
  assert.equal(a, b);
  assert.equal(await revealBell(B, SEED), a);
  assert.equal(w.fake.history.length, sent + 1, "one reveal, no second commit");
  // A commitment for the next Bell is still welcome after this one revealed.
  w.fake.clock = ringTs(B + 1) - 10;
  await commitBell(B + 1, Buffer.alloc(32, 3));
});

test("concurrent Bell requests with different payloads receive their own results", async () => {
  const w = world();
  const different = Buffer.alloc(32, 1);
  w.fake.clock = ringTs(B) - 10;
  await Promise.all([
    commitBell(B, COMMITMENT),
    assert.rejects(commitBell(B, different), refusedWith(409, /another commitment/)),
  ]);

  w.fake.clock = revealTs(B);
  await Promise.all([
    assert.rejects(revealBell(B, different), refusedWith(400, /BellSeedMismatch/)),
    revealBell(B, SEED),
  ]);
  assert.deepEqual(w.fake.history.map((entry) => entry.instructions), [["commit_bell"], ["reveal_bell"]]);
});

test("refusals: a late commit, another commitment, an early or wrong reveal, a reveal with nothing committed", async () => {
  const w = world();
  w.fake.clock = ringTs(B);
  await assert.rejects(commitBell(B, COMMITMENT), refusedWith(409, /BellStarted/));
  w.fake.clock = ringTs(B) - 1;
  await assert.rejects(revealBell(B, SEED), refusedWith(409, /no commitment on chain/));
  await commitBell(B, COMMITMENT);
  await assert.rejects(commitBell(B, Buffer.alloc(32, 1)), refusedWith(409, /another commitment/));
  w.fake.clock = revealTs(B);
  await assert.rejects(revealBell(B, Buffer.alloc(32, 9)), refusedWith(400, /BellSeedMismatch/));
  await assert.rejects(revealBell(B, Buffer.alloc(31)), refusedWith(400, /32 bytes/));
  await assert.rejects(commitBell(-1, COMMITMENT), refusedWith(400, /u32/));
  await assert.rejects(commitBell(2 ** 32, COMMITMENT), refusedWith(400, /u32/));
  // Nothing was sent for any refusal above but the one commit.
  assert.deepEqual(w.fake.history.map((h) => h.instructions).flat().filter((n) => n.endsWith("_bell")), ["commit_bell"]);
});

test("the program's own refusals, sent past the server's checks: Unauthorized, BellStarted, TooEarlyToReveal, BellSeedMismatch, AlreadyRevealed", async () => {
  const w = world();
  const stranger = funded(w.fake);
  const asAuthority = (ix: TransactionInstruction) => w.fake.send([ix]);
  const asStranger = (ix: TransactionInstruction) => sendAs(w, ix, stranger);
  w.fake.clock = ringTs(B) - 100;
  await assert.rejects(asStranger(commitBellIx(w.fake.programId, stranger.publicKey, B, COMMITMENT)), (err) => isProgramError(err, "Unauthorized"));
  w.fake.clock = ringTs(B);
  await assert.rejects(asAuthority(commitBellIx(w.fake.programId, w.fake.authority, B, COMMITMENT)), (err) => isProgramError(err, "BellStarted"));
  w.fake.clock = ringTs(B) - 100;
  await asAuthority(commitBellIx(w.fake.programId, w.fake.authority, B, COMMITMENT));
  // Anyone may reveal: here a stranger pays the fee.
  await assert.rejects(asStranger(revealBellIx(w.fake.programId, stranger.publicKey, B, SEED)), (err) => isProgramError(err, "TooEarlyToReveal"));
  w.fake.clock = revealTs(B);
  await assert.rejects(asStranger(revealBellIx(w.fake.programId, stranger.publicKey, B, Buffer.alloc(32))), (err) => isProgramError(err, "BellSeedMismatch"));
  await asStranger(revealBellIx(w.fake.programId, stranger.publicKey, B, SEED));
  await assert.rejects(asStranger(revealBellIx(w.fake.programId, stranger.publicKey, B, SEED)), (err) => isProgramError(err, "AlreadyRevealed"));
  assert.equal(errorCode("BellSeedMismatch") - errorCode("BellStarted"), 3);
});

async function sendAs(w: ReturnType<typeof world>, ix: TransactionInstruction, signer: Keypair): Promise<string> {
  const tx = new Transaction({ feePayer: signer.publicKey, recentBlockhash: await w.fake.recentBlockhash() }).add(ix);
  tx.sign(signer);
  return w.fake.sendRaw(tx.serialize());
}
