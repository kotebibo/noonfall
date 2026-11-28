// Pools on chain, driven by the server (T-018, contracts C5 and C6), on the fake chain: the
// authority opens a pool, members stake with their characters through co-signed transactions,
// a verified clear is posted with the descent's records, and settlement pays every member in an
// order the program accepts and closes the pool only when paid + rake equals the stakes.

import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import type { Keypair } from "@solana/web3.js";
import { ChainRefusal } from "../../src/chain/characters.ts";
import { beginDescent, onRunVerified, onRunVoid, pools, roomPool, useChain } from "../../src/chain/hooks.ts";
import { FIRST_FEATURES, configAddress, memberAddress, poolAddress } from "../../src/chain/layout.ts";
import type { PublicKey } from "@solana/web3.js";
import { character, funded, levelTwo, patch, runId, signAndSend, withServer, world, type World } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

const ENTRY = 50_000_000n;
const ROOMS = ["AAAA", "BBBB", "CCCC", "DDDD"];

/** A member: a funded wallet and its level-2 character, as a band I pool asks. */
async function member(w: World, i: number): Promise<{ owner: Keypair; asset: string }> {
  const owner = funded(w.fake);
  const asset = await character(w, owner, "alive", ["vanguard", "striker", "ranger"][i % 3], `Member ${i}`);
  levelTwo(w.fake, asset);
  return { owner, asset };
}

async function stake(w: World, poolId: string, room: string, m: { owner: Keypair; asset: string }): Promise<string> {
  const { transaction } = await pools().entryTransaction(poolId, { room, wallet: m.owner.publicKey.toBase58(), character: m.asset });
  return signAndSend(w.fake, transaction, m.owner);
}

async function open(w: World, over: Record<string, unknown> = {}) {
  return pools().create({ rift: 1, band: 1, partySize: 3, entryLamports: ENTRY, closesTs: w.fake.clock + 3_600, rakeBps: 1_000, minParties: 4, ...over });
}

test("without a chain the pool list is empty and the rest refuses", async () => {
  useChain(undefined);
  await withServer(async (call) => {
    assert.deepEqual((await call("GET", "/api/pools")).body, []);
    assert.equal((await call("GET", "/api/pools/1")).status, 503);
    assert.equal((await call("GET", "/api/poolsx")).status, 404);
  });
});

test("a pool is opened as class 1 with its band's rules, and listed from the chain", async () => {
  const w = world();
  await assert.rejects(open(w, { partySize: 6 }), (err: ChainRefusal) => err.status === 400);
  await assert.rejects(open(w, { minParties: 3 }), (err: ChainRefusal) => err.status === 400);
  await assert.rejects(open(w, { entryLamports: 999_999n }), (err: ChainRefusal) => err.status === 400);
  const opened = await open(w);
  assert.equal(opened.poolId, "1");
  assert.equal((await open(w, { band: 2 })).poolId, "2", "the next id is one above the largest");
  await withServer(async (call) => {
    const list = (await call("GET", "/api/pools")).body;
    assert.deepEqual(list[0], {
      id: "1", rift: 1, class: 1, band: 1, entryLevel: 2, levelCap: 3, bestGrade: 7, partySize: 3,
      entryLamports: 50_000_000, closesTs: w.fake.clock + 3_600, parties: 0, state: "open",
    });
    assert.deepEqual([list[1].band, list[1].entryLevel, list[1].levelCap, list[1].bestGrade], [2, 4, 5, 5]);
    const detail = (await call("GET", "/api/pools/1")).body;
    assert.deepEqual([detail.rakeBps, detail.minParties, detail.standings, detail.seed], [1_000, 4, [], null]);
    assert.equal((await call("GET", "/api/pools/9")).status, 404);
  });
});

test("entries: co-signed stakes with characters, refused where the program would refuse them", async () => {
  const w = world();
  const { poolId } = await open(w);
  const [a, b, c, d] = await Promise.all([0, 1, 2, 3].map((i) => member(w, i)));
  const fresh = funded(w.fake);
  const levelOne = await character(w, fresh);
  await withServer(async (call) => {
    const enter = (body: Record<string, unknown>, id = poolId) => call("POST", `/api/pools/${id}/enter`, body);
    const wallet = (m: { owner: Keypair }) => m.owner.publicKey.toBase58();
    assert.equal((await enter({ room: "AAAA", wallet: fresh.publicKey.toBase58(), character: levelOne })).status, 409, "level 1 is below band I");
    assert.equal((await enter({ room: "AAAA", wallet: wallet(b), character: a.asset })).status, 403, "another wallet's character");
    assert.equal((await enter({ room: "no", wallet: wallet(a), character: a.asset })).status, 400);
    assert.equal((await enter({ room: "AAAA", wallet: wallet(a), character: a.asset }, "99")).status, 404);

    const first = await enter({ room: "AAAA", wallet: wallet(a), character: a.asset });
    assert.equal(first.status, 200);
    assert.deepEqual([first.body.kind, first.body.partyId], ["enter", "1"]);
    assert.equal((await enter({ room: "AAAA", wallet: wallet(b), character: b.asset })).status, 409, "the first member has not staked yet");
    await signAndSend(w.fake, first.body.transaction, a.owner);
    assert.deepEqual(roomPool("AAAA"), { poolId, band: 1, partyId: "1" });
    assert.equal(roomPool("ZZZZ"), undefined);

    const second = await enter({ room: "AAAA", wallet: wallet(b), character: b.asset });
    assert.equal(second.body.kind, "join");
    await signAndSend(w.fake, second.body.transaction, b.owner);
    assert.equal((await enter({ room: "BBBB", wallet: wallet(b), character: b.asset })).status, 409, "one party per wallet and pool");
    await stake(w, poolId, "AAAA", c);
    assert.equal((await enter({ room: "AAAA", wallet: wallet(d), character: d.asset })).status, 409, "the party is full");
    const { poolId: other } = await open(w);
    assert.equal((await enter({ room: "AAAA", wallet: wallet(d), character: d.asset }, other)).status, 409, "the room plays another pool");

    const detail = (await call("GET", `/api/pools/${poolId}`)).body;
    assert.equal(detail.parties, 1);
    assert.deepEqual(detail.standings[0].members, [wallet(a), wallet(b), wallet(c)]);
    assert.deepEqual(detail.standings[0].characters, [a.asset, b.asset, c.asset]);
    assert.equal(detail.standings[0].room, "AAAA");
    assert.equal(detail.standings[0].full, true);
    assert.equal(detail.payouts.totalLamports, 150_000_000);
    assert.equal(await w.fake.balance(poolAddress(w.fake.programId, BigInt(poolId))) >= 150_000_000n, true);

    w.fake.advanceClock(3_600);
    assert.equal((await enter({ room: "BBBB", wallet: wallet(d), character: d.asset })).status, 409, "entries have closed");
  });
});

/** Four full parties of three and one that never fills; returns the members by room. */
async function fill(w: World, poolId: string) {
  const parties: Record<string, { owner: Keypair; asset: string }[]> = {};
  let i = 0;
  for (const room of ROOMS) {
    parties[room] = [];
    for (let slot = 0; slot < 3; slot++) {
      const m = await member(w, i++);
      await stake(w, poolId, room, m);
      parties[room].push(m);
    }
  }
  const lone = await member(w, i++);
  await stake(w, poolId, "EEEE", lone);
  parties.EEEE = [lone];
  return parties;
}

function run(id: string, poolId: string, party: { owner: Keypair; asset: string }[], clearTick: number, deaths = 0) {
  return {
    runId: id, room: "AAAA", ranks: true, practice: false, poolId, rift: 1,
    players: party.map((m, slot) => ({ slot, name: `p${slot}`, character: m.asset, wallet: m.owner.publicKey.toBase58() })),
    sheets: [], outcome: "clear", ticks: clearTick + 900, clearTick, deaths,
    inputHash: "ab".repeat(32), stateHash: "cd".repeat(32), seed: "07".repeat(32),
    delvers: party.map((m, slot) => ({ slot, asset: m.asset, xpGained: 0, xp: 3, level: 2, firstKills: [], essences: [], alive: true, death: null })),
    items: [],
  };
}

async function play(poolId: string, party: { owner: Keypair; asset: string }[], n: number, clearTick: number, deaths = 0) {
  const id = runId(1_000 + n);
  const sheets = await beginDescent({ runId: id, rift: 1, poolId, practice: false, characters: party.map((m) => m.asset) });
  assert.equal(sheets.length, party.length);
  return onRunVerified(run(id, poolId, party, clearTick, deaths));
}

test("the band exception credits a matching pool record and ignores voids and retries", async () => {
  const w = world();
  const { poolId } = await open(w, { partySize: 1 });
  const pool = poolAddress(w.fake.programId, BigInt(poolId));
  const [inside, outside] = await Promise.all([member(w, 0), member(w, 1)]);
  const members = [inside, outside];
  for (const [i, m] of members.entries()) {
    patch(w.fake, m.asset, { level: 3, xp: 9 });
    await stake(w, poolId, ROOMS[i], m);
  }
  const count = (m: typeof inside) => w.fake.read("Membership", memberAddress(w.fake.programId, pool, m.owner.publicKey))!.recorded_pool_descents;
  const lock = (m: typeof inside, n: number, inPool = true) =>
    beginDescent({ runId: runId(n), rift: 1, characters: [m.asset], ...(inPool ? { poolId } : {}) });
  const grown = (m: typeof inside, n: number) => {
    const result = run(runId(n), poolId, [m], 4_500);
    Object.assign(result.delvers[0], { xpGained: 13, xp: 22, level: 4 });
    return { ...result, ranks: false };
  };

  await lock(inside, 11);
  assert.equal(count(inside), 0);
  await assert.rejects(lock(inside, 11, false), /locked for another membership/);
  await onRunVerified(grown(inside, 11));
  assert.equal(count(inside), 1);
  assert.deepEqual(await onRunVerified(grown(inside, 11)), []);
  assert.equal(count(inside), 1);
  await lock(inside, 12);

  await lock(outside, 13);
  await onRunVoid(run(runId(13), poolId, [outside], 4_500));
  assert.equal(count(outside), 0);
  await lock(outside, 14, false);
  await onRunVerified(grown(outside, 14));
  assert.equal(count(outside), 0);
  await assert.rejects(lock(outside, 15), /band 1 ends at level 3/);
});

test("a pool from creation to an exact-sum close: clears, payouts in order, the rake, and a second settlement pays nobody", async () => {
  const w = world();
  const { poolId } = await open(w);
  const parties = await fill(w, poolId);

  // A pool attempt locks against the pool and its party; a stranger to the party is refused.
  await assert.rejects(beginDescent({ runId: runId(5), rift: 1, poolId, characters: [parties.AAAA[0].asset, parties.BBBB[0].asset] }), (err: ChainRefusal) => err.status === 409);
  await assert.rejects(beginDescent({ runId: runId(6), rift: 2, poolId, characters: parties.AAAA.map((m) => m.asset) }), (err: ChainRefusal) => /rift/.test(err.message));

  await play(poolId, parties.AAAA, 1, 6_000, 2);
  await play(poolId, parties.AAAA, 2, 6_000, 1); // the same ticks, fewer deaths: better
  await play(poolId, parties.BBBB, 3, 5_400);
  const id = runId(1_003);
  assert.deepEqual(await onRunVerified(run(id, poolId, parties.BBBB, 5_400)), [], "a retry posts no second clear");
  const posted = w.fake.history.filter((h) => h.instructions.includes("post_clear"));
  assert.equal(posted.length, 3);
  assert.deepEqual(posted[0].instructions, ["post_clear", "record_descent"], "the clear travels with slot 0's record");
  // A rejected run does not rank: its records are written, no clear is posted.
  const rejected = runId(1_010);
  await beginDescent({ runId: rejected, rift: 1, poolId, characters: parties.CCCC.map((m) => m.asset) });
  await onRunVerified({ ...run(rejected, poolId, parties.CCCC, 4_000), ranks: false });
  assert.equal(w.fake.history.filter((h) => h.instructions.includes("post_clear")).length, 3);

  const svc = pools();
  assert.equal((await svc.settle(poolId)).state, "open", "entries are still open");
  w.fake.advanceClock(3_600);
  assert.equal((await svc.settle(poolId)).state, "posting", "clears may still be posted for 600 s");
  w.fake.advanceClock(600);

  const authorityBefore = await w.fake.balance(w.fake.authority);
  const treasuryBefore = await w.fake.balance(w.fake.read("Config", configAddress(w.fake.programId))!.treasury as PublicKey);
  const balances = async () => Promise.all(Object.values(parties).flat().map((m) => w.fake.balance(m.owner.publicKey)));
  const before = await balances();
  const settled = await svc.settleDue();
  assert.equal(settled.length, 1);
  assert.equal(settled[0].state, "closed");
  assert.equal(settled[0].refund, false);
  const after = await balances();
  const gained = after.map((x, i) => x - before[i]);
  // 13 stakes of 0.05 SOL: 650,000,000 in. Rake 10% of the 600,000,000 of the four full parties.
  // One paid place (N = 4): BBBB takes the 540,000,000 pot, 180,000,000 each; EEEE's stake goes back.
  assert.deepEqual(gained, [0n, 0n, 0n, 180_000_000n, 180_000_000n, 180_000_000n, 0n, 0n, 0n, 0n, 0n, 0n, 50_000_000n]);
  const treasury = w.fake.read("Config", configAddress(w.fake.programId))!.treasury as PublicKey;
  assert.equal((await w.fake.balance(treasury)) - treasuryBefore, 60_000_000n, "the rake goes to the treasury (CR-006)");
  assert.ok((await w.fake.balance(w.fake.authority)) <= authorityBefore, "and none of it to the authority");
  const pool = w.fake.read("RiftPool", poolAddress(w.fake.programId, BigInt(poolId)))!;
  assert.equal(pool.closed, true);
  assert.equal(pool.paid_lamports + 60_000_000n, pool.total_lamports, "paid + rake = stakes");

  const sent = w.fake.history.length;
  assert.equal((await svc.settle(poolId)).state, "closed");
  assert.deepEqual(await svc.settleDue(), []);
  assert.equal(w.fake.history.length, sent, "running settlement again sends nothing");

  await withServer(async (call) => {
    const detail = (await call("GET", `/api/pools/${poolId}`)).body;
    assert.equal(detail.state, "closed");
    assert.match(detail.seed, /^[0-9a-f]{64}$/);
    assert.match(detail.resultsHash, /^[0-9a-f]{64}$/);
    assert.deepEqual(detail.standings.map((s: any) => [s.room, s.rank, s.ticks, s.deaths, s.attempts, s.lamports]), [
      ["BBBB", 1, 5_400, 0, 1, 540_000_000],
      ["AAAA", 2, 6_000, 1, 2, 0],
      ["CCCC", 0, null, null, 0, 0],
      ["DDDD", 0, null, null, 0, 0],
      ["EEEE", 0, null, null, 0, 50_000_000],
    ]);
    assert.deepEqual(detail.standings[0].paid, [true, true, true]);
  });
});

test("a settlement cut short (the close failed after the payouts) resumes where the chain says it stopped", async () => {
  const w = world();
  const { poolId } = await open(w);
  const parties = await fill(w, poolId);
  await play(poolId, parties.CCCC, 1, 5_000);
  w.fake.advanceClock(4_200);
  // The cluster fails after the first batch of payouts.
  const original = w.fake.send.bind(w.fake);
  let sends = 0;
  w.fake.send = async (ixs, opts) => {
    if (++sends === 2) throw new Error("the cluster went away");
    return original(ixs, opts);
  };
  await assert.rejects(pools().settle(poolId), /went away/);
  w.fake.send = original;
  const paidOnce = w.fake.history.filter((h) => h.instructions.includes("pay_out")).flatMap((h) => h.instructions.filter((n) => n === "pay_out")).length;
  assert.ok(paidOnce > 0);
  const resumed = await pools().settle(poolId);
  assert.equal(resumed.state, "closed");
  const payOuts = w.fake.history.flatMap((h) => h.instructions.filter((n) => n === "pay_out")).length;
  assert.equal(payOuts, 4, "three prize shares and one stake back, each paid once");
});

test("too few full parties: every stake goes back, no rake, and the close says refund", async () => {
  const w = world();
  const { poolId } = await open(w);
  const ms = await Promise.all([0, 1, 2, 3].map((i) => member(w, i)));
  for (const m of ms.slice(0, 3)) await stake(w, poolId, "AAAA", m);
  await stake(w, poolId, "BBBB", ms[3]);
  await play(poolId, ms.slice(0, 3), 1, 5_000);
  w.fake.advanceClock(3_600);
  const before = await Promise.all(ms.map((m) => w.fake.balance(m.owner.publicKey)));
  const authorityBefore = await w.fake.balance(w.fake.authority);
  const treasury = w.fake.read("Config", configAddress(w.fake.programId))!.treasury as PublicKey;
  const treasuryBefore = await w.fake.balance(treasury);
  const settled = await pools().settle(poolId, { force: true });
  assert.equal(settled.state, "closed");
  assert.equal(settled.refund, true);
  const after = await Promise.all(ms.map((m) => w.fake.balance(m.owner.publicKey)));
  assert.deepEqual(after.map((x, i) => x - before[i]), [ENTRY, ENTRY, ENTRY, ENTRY]);
  assert.equal(await w.fake.balance(treasury), treasuryBefore, "no rake on a refund");
  assert.equal(w.fake.read("RiftPool", poolAddress(w.fake.programId, BigInt(poolId))), undefined, "a refunded pool's account is closed (CR-006)");
  assert.ok((await w.fake.balance(w.fake.authority)) > authorityBefore, "its rent goes back to the authority");
});

test("the pool seed is kept before create_pool and revealed at the close against its commitment", async () => {
  // PR #26's build keeps a refunded pool's account, so the revealed seed can be read there.
  const w = world(FIRST_FEATURES);
  const { poolId, seedCommitment } = await open(w);
  const seed = pools().seedOf(BigInt(poolId));
  const { createHash } = await import("node:crypto");
  assert.equal(createHash("sha256").update(seed).digest("hex"), seedCommitment);
  w.fake.advanceClock(3_600);
  const settled = await pools().settle(poolId, { force: true });
  assert.equal(settled.refund, true, "an empty pool is refunded");
  const pool = w.fake.read("RiftPool", poolAddress(w.fake.programId, BigInt(poolId)))!;
  assert.equal((pool.seed as Buffer).toString("hex"), seed.toString("hex"));
});
