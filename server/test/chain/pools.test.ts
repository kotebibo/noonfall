import assert from "node:assert/strict";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { beforeEach, test } from "node:test";
import { handlePoolRequest, onRunVerified, type VerifiedRun } from "../../src/chain/hooks.ts";
import { CLEAR_WINDOW_SECONDS, findPool, openPool, recordClear, resetPools, seatMember, type PoolSpec } from "../../src/chain/pools.ts";

const NOW = 1_800_000_000;
const spec = (over: Partial<PoolSpec> = {}): PoolSpec => ({
  id: "7",
  rift: 1,
  class: 0,
  band: 1,
  partySize: 3,
  entryLamports: 50_000_000n,
  closesTs: Math.floor(Date.now() / 1000) + 3_600,
  rakeBps: 1_000,
  minParties: 4,
  ...over,
});
const hash = (byte: string) => byte.repeat(32);
const wallets = (room: string, size = 3) => Array.from({ length: size }, (_, slot) => `${room}-wallet-${slot}`);

function seatRoom(poolId: string, room: string, size = 3): void {
  for (const wallet of wallets(room, size)) seatMember(poolId, room, wallet);
}

function run(room: string, over: Partial<VerifiedRun> = {}): VerifiedRun {
  return {
    runId: `run-${room}`,
    room,
    poolId: "7",
    players: wallets(room).map((wallet, slot) => ({ slot, name: `p${slot}`, kit: "vanguard", wallet })),
    outcome: "clear",
    ticks: 5_400,
    deaths: 0,
    inputHash: hash("ab"),
    stateHash: hash("cd"),
    seed: hash("07"),
    ...over,
  };
}

/** Asks the hooks over real HTTP, the way index.ts does. */
async function get(path: string): Promise<{ status: number; body: any }> {
  const server = createServer(async (req, res) => {
    const url = new URL(req.url ?? "/", "http://localhost");
    if (!(await handlePoolRequest(req, res, url))) {
      res.writeHead(404, { "content-type": "application/json" });
      res.end('{"error":"not found"}');
    }
  });
  await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", resolve));
  try {
    const response = await fetch(`http://127.0.0.1:${(server.address() as AddressInfo).port}${path}`);
    return { status: response.status, body: await response.json() };
  } finally {
    server.close();
  }
}

beforeEach(resetPools);

test("with no pools the list is empty, as the foundation answered", async () => {
  assert.deepEqual(await get("/api/pools"), { status: 200, body: [] });
  assert.equal((await get("/api/pools/7")).status, 404);
  // Anything else under /api/pools is left to the caller.
  assert.deepEqual(await get("/api/pools/7/enter"), { status: 404, body: { error: "not found" } });
});

test("seating follows the program: one wallet per pool, no joining a full party, no late entry", () => {
  openPool(spec());
  assert.throws(() => openPool(spec()), /already exists/);
  assert.throws(() => openPool(spec({ id: "8", partySize: 6 })), /invalid pool/);
  assert.throws(() => openPool(spec({ id: "8", rakeBps: 2_001 })), /invalid pool/);
  // The program's limits: at least four parties, an entry of at least 1,000,000, band 1 to 5.
  assert.throws(() => openPool(spec({ id: "8", minParties: 3 })), /invalid pool/);
  assert.throws(() => openPool(spec({ id: "8", entryLamports: 999_999n })), /invalid pool/);
  assert.throws(() => openPool(spec({ id: "8", band: 0 })), /invalid pool/);
  assert.throws(() => openPool(spec({ id: "8", band: 6 })), /invalid pool/);
  assert.throws(() => openPool(spec({ id: "8", closesTs: NOW }), NOW), /future/);

  seatRoom("7", "AAAA");
  assert.deepEqual(findPool("7")!.parties.get("AAAA")!.members, wallets("AAAA"));
  assert.throws(() => seatMember("7", "AAAA", "late"), /already full/);
  assert.throws(() => seatMember("7", "BBBB", "AAAA-wallet-1"), /already in a party/);
  assert.throws(() => seatMember("7", "BBBB", "someone", findPool("7")!.closesTs), /closed/);
  assert.throws(() => seatMember("9", "BBBB", "someone"), /no such pool/);
});

test("a verified clear is counted for its party, and the best of three is kept", async () => {
  openPool(spec());
  for (const room of ["AAAA", "BBBB", "CCCC", "DDDD"]) seatRoom("7", room);
  seatMember("7", "EEEE", "EEEE-wallet-0"); // a party that never fills

  assert.equal(await onRunVerified(run("AAAA", { ticks: 6_000, deaths: 2 })), undefined, "no transaction is sent yet");
  await onRunVerified(run("AAAA", { ticks: 6_200, deaths: 0 })); // slower: not better
  await onRunVerified(run("AAAA", { ticks: 6_000, deaths: 1 })); // the same ticks, fewer deaths: better
  await onRunVerified(run("AAAA", { ticks: 100, deaths: 0 })); // a fourth attempt does not count
  const first = findPool("7")!.parties.get("AAAA")!;
  // The best is the third clear counted in the pool: its sequence number is 3.
  assert.deepEqual([first.attempts, first.clear!.ticks, first.clear!.deaths, first.clear!.attempt, first.clear!.seq], [3, 6_000, 1, 3, 3]);

  await onRunVerified(run("BBBB", { ticks: 5_400 }));
  assert.equal(findPool("7")!.parties.get("BBBB")!.clear!.seq, 4);
  // None of these count: a wipe, a run outside any pool, strangers in the room, an unfilled party.
  await onRunVerified(run("CCCC", { outcome: "wipe" }));
  await onRunVerified(run("CCCC", { poolId: undefined }));
  await onRunVerified(run("CCCC", { players: run("DDDD").players }));
  assert.equal(findPool("7")!.parties.get("CCCC")!.attempts, 0);
  const lone = recordClear("7", "EEEE", { ticks: 1, deaths: 0, inputHash: hash("ab"), stateHash: hash("cd"), wallets: ["EEEE-wallet-0"] });
  assert.deepEqual(lone, { counted: false, best: false, reason: "the party never filled" });

  const { status, body } = await get("/api/pools/7");
  assert.equal(status, 200);
  assert.deepEqual(
    { id: body.id, rift: body.rift, class: body.class, band: body.band, partySize: body.partySize, entryLamports: body.entryLamports, parties: body.parties, state: body.state },
    { id: "7", rift: 1, class: 0, band: 1, partySize: 3, entryLamports: 50_000_000, parties: 5, state: "open" },
  );
  // Four full parties and one stake that goes straight back: 650,000,000 in, 60,000,000 rake on
  // the 600,000,000 of the full parties, and the fastest party takes the 540,000,000 pot.
  assert.deepEqual(body.standings.map((s: any) => [s.room, s.rank, s.ticks, s.lamports]), [
    ["BBBB", 1, 5_400, 540_000_000],
    ["AAAA", 2, 6_000, 0],
    ["CCCC", 0, null, 0],
    ["DDDD", 0, null, 0],
    ["EEEE", 0, null, 50_000_000],
  ]);
  assert.deepEqual(
    { refund: body.payouts.refund, total: body.payouts.totalLamports, rake: body.payouts.rakeLamports, places: body.payouts.paidPlaces },
    { refund: false, total: 650_000_000, rake: 60_000_000, places: 1 },
  );
  const paid = body.payouts.members.reduce((sum: number, m: any) => sum + m.lamports, 0);
  assert.equal(paid + body.payouts.rakeLamports, body.payouts.totalLamports);

  // As on-chain, a clear can still be counted for a while after entries stop, then not at all.
  const closes = findPool("7")!.closesTs;
  const late = { ticks: 5_000, deaths: 0, inputHash: hash("ab"), stateHash: hash("cd"), wallets: wallets("CCCC") };
  assert.equal(recordClear("7", "CCCC", late, closes + CLEAR_WINDOW_SECONDS - 1).counted, true);
  assert.deepEqual(recordClear("7", "DDDD", { ...late, wallets: wallets("DDDD") }, closes + CLEAR_WINDOW_SECONDS), {
    counted: false,
    best: false,
    reason: "the posting window has closed",
  });
  assert.equal(findPool("7")!.clearsPosted, 5);

  const list = await get("/api/pools");
  assert.deepEqual(list.body, [{ id: "7", rift: 1, class: 0, band: 1, partySize: 3, entryLamports: 50_000_000, closesTs: body.closesTs, parties: 5, state: "open" }]);
});
