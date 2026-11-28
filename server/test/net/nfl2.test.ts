// Header v2 and stamp records (contract C3 as amended for M2, C13) against the shared Bell
// vector bell_floor1_duo.nfl, which game/sim/nfl.gd wrote: nfl.ts and nfl.gd must agree on
// every byte of it.

import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { test } from "node:test";
import {
  decode,
  encode,
  FLAG_BELL,
  FLAG_SALTED,
  FLAG_TETHERED,
  HEADER_FIXED_V2,
  headerBytes,
  InputHashChain,
  inputHash,
  NflError,
  splitStamps,
  STAMP_ABSENT,
  STAMP_WARDEN_ROLL,
  stampRecord,
  tickCount,
  type NflLog,
} from "../../src/net/nfl.ts";
import { baseline, sheetHash } from "../../src/net/sheets.ts";
import { VECTORS_DIR } from "./helpers.ts";

const sha256 = (data: Uint8Array) => createHash("sha256").update(data).digest("hex");
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");

interface BellRun {
  file: string;
  fileBytes: number;
  headerBytes: number;
  headerHash: string;
  flags: number;
  bell: number;
  bellOffset: number;
  floor: number;
  riftCooldown: number;
  seed: string;
  partySeed: string;
  sheets: string[];
  sheetHashes: string[];
  players: number;
  stampedTicks: number[];
  simVersion?: number;
  result: { inputHash: string; ticks: number; ignoredRows: number };
}

const vectors = JSON.parse(readFileSync(join(VECTORS_DIR, "vectors.json"), "utf8")) as { simVersion: number; bellRuns: BellRun[] };

for (const run of vectors.bellRuns) {
  test(`Bell vector ${run.file}: header v2, stamps, input hash and identical re-encoding`, () => {
    const bytes = readFileSync(join(VECTORS_DIR, run.file));
    assert.equal(bytes.length, run.fileBytes);
    const log = decode(bytes);
    assert.equal(log.version, 2);
    assert.equal(log.simVersion, vectors.simVersion);
    assert.equal(log.flags, run.flags);
    assert.equal(log.bell, run.bell);
    assert.equal(log.bellOffset, run.bellOffset);
    assert.equal(log.rift, run.floor, "the place is the entry floor");
    assert.equal(log.riftCooldown, run.riftCooldown);
    assert.equal(hex(log.seed), run.seed);
    assert.equal(hex(log.partySeed!), run.partySeed);
    assert.deepEqual(log.sheetHashes.map(hex), run.sheetHashes);
    assert.equal(headerBytes(log).length, run.headerBytes);
    assert.equal(sha256(headerBytes(log)), run.headerHash);
    assert.equal(hex(inputHash(log)), run.result.inputHash);
    assert.equal(tickCount(log), run.result.ticks + run.result.ignoredRows);
    // The vector's stamped ticks are row indices, as the log keeps them (row index t is TICK t + 1).
    assert.deepEqual([...log.stamps!.keys()], run.stampedTicks);
    assert.ok(encode(log).equals(bytes), "re-encoding a decoded file gives the identical bytes");
  });

  test(`Bell vector ${run.file}: its sheet hashes are its sheets'`, () => {
    assert.deepEqual(run.sheets.map((id) => hex(sheetHash(baseline(id)!, vectors.simVersion))), run.sheetHashes);
  });

  test(`Bell vector ${run.file}: the input hash chain built tick by tick is the file's`, () => {
    const log = decode(readFileSync(join(VECTORS_DIR, run.file)));
    const chain = new InputHashChain(headerBytes(log));
    const size = log.sheetHashes.length * 4;
    for (let t = 0; t < tickCount(log); t++) chain.add(log.rows.subarray(t * size, (t + 1) * size), log.stamps!.get(t));
    assert.equal(hex(chain.value), run.result.inputHash);
  });
}

function riftLog(rows: number[][], stamps?: Map<number, Uint8Array>): NflLog {
  return {
    simVersion: 18,
    seed: Buffer.alloc(32, 9),
    rift: 2,
    sheetHashes: [Buffer.alloc(32, 1)],
    rows: Buffer.from(rows.flat()),
    stamps,
  };
}

const absent = (slot: number, state: number) => stampRecord(STAMP_ABSENT, Uint8Array.of(slot, state));
const roll = (rift: number, opening: number, draws: number[]) => stampRecord(STAMP_WARDEN_ROLL, Uint8Array.of(rift & 0xff, rift >> 8, opening, ...draws));

test("every writer writes NFL2: a rift run has flags 0 and zero Bell fields", () => {
  const bytes = encode(riftLog([[1, 2, 3, 4]]));
  assert.equal(bytes.toString("ascii", 0, 4), "NFL2");
  assert.equal(headerBytes(riftLog([])).length, HEADER_FIXED_V2 + 32);
  assert.equal(bytes[43], 0);
  assert.ok(bytes.subarray(44, 88).every((b) => b === 0));
  const back = decode(bytes);
  assert.equal(back.version, 2);
  assert.equal(back.rift, 2);
  assert.equal(back.stamps?.size, 0);
});

test("a party of three has a 184-byte header", () => {
  assert.equal(headerBytes({ ...riftLog([]), sheetHashes: [1, 2, 3].map((n) => Buffer.alloc(32, n)) }).length, 184);
});

test("stamp groups stand before their tick, which starts a new row group, and the hash takes them in", () => {
  const held = [3, 64, 1, 0];
  const rows = Array.from({ length: 10 }, () => held);
  const stamps = new Map<number, Uint8Array>([[4, Buffer.concat([absent(0, 1), roll(1, 0, [80, 47, 26])])]]);
  const log = riftLog(rows, stamps);
  const bytes = encode(log);
  const body = bytes.subarray(HEADER_FIXED_V2 + 32);
  // [4][row] then [0][absent] [0][warden_roll] then [6][row]
  assert.deepEqual([...body.subarray(0, 5)], [4, ...held]);
  assert.deepEqual([...body.subarray(5, 5 + 5)], [0, STAMP_ABSENT, 2, 0, 1]);
  assert.deepEqual([...body.subarray(10, 10 + 9)], [0, STAMP_WARDEN_ROLL, 6, 1, 0, 0, 80, 47, 26]);
  assert.deepEqual([...body.subarray(19)], [6, ...held]);
  const back = decode(bytes);
  assert.deepEqual([...back.stamps!.keys()], [4]);
  assert.ok(Buffer.from(back.stamps!.get(4)!).equals(Buffer.from(stamps.get(4)!)));
  assert.ok(encode(back).equals(bytes));

  let h = createHash("sha256").update(headerBytes(log)).digest();
  for (let t = 0; t < 10; t++) {
    const step = createHash("sha256").update(h).update(Buffer.from(held));
    if (t === 4) step.update(stamps.get(4)!);
    h = step.digest();
  }
  assert.equal(hex(inputHash(log)), hex(h));
  assert.notEqual(hex(inputHash(log)), hex(inputHash(riftLog(rows))), "a stamp changes the hash where it stands");
});

test("Bell headers carry the flags, the Bell, the offset, the party seed and the cooldown", () => {
  const log: NflLog = {
    ...riftLog([[0, 0, 0, 0]]),
    rift: 1,
    flags: FLAG_BELL | FLAG_TETHERED | FLAG_SALTED,
    bell: 987654,
    bellOffset: 7200,
    partySeed: Buffer.alloc(32, 0xab),
    riftCooldown: 2,
  };
  const header = headerBytes(log);
  assert.equal(header[43], 7);
  assert.equal(header.readUInt32LE(44), 987654);
  assert.equal(header.readUInt32LE(48), 7200);
  assert.ok(header.subarray(52, 84).every((b) => b === 0xab));
  assert.equal(header.readUInt32LE(84), 2);
  const back = decode(encode(log));
  assert.equal(back.bell, 987654);
  assert.equal(back.bellOffset, 7200);
  assert.equal(back.riftCooldown, 2);
});

test("decode and encode refuse what nfl.gd refuses in v2", () => {
  const good = encode(riftLog([[1, 2, 3, 4]], new Map([[0, absent(0, 1)]])));
  const fixed = HEADER_FIXED_V2 + 32;
  const broken = (change: (bytes: Buffer) => Buffer | void): Buffer => {
    const bytes = Buffer.from(good);
    return change(bytes) ?? bytes;
  };
  const cases: [string, Buffer, RegExp][] = [
    ["flag bit 3", broken((b) => void (b[43] = 8)), /flag bits/],
    ["Bell fields without the Bell flag", broken((b) => void b.writeUInt32LE(5, 44)), /not a Bell descent/],
    ["an unknown stamp kind", broken((b) => void (b[fixed + 1] = 9)), /unknown stamp kind/],
    ["the salt is never written", broken((b) => void (b[fixed + 1] = 1)), /unknown stamp kind/],
    ["a wrong length", broken((b) => void (b[fixed + 2] = 3)), /unknown stamp kind|wrong length/],
    ["stamps with no tick after them", good.subarray(0, fixed + 5), /no tick after them/],
    ["a truncated header", good.subarray(0, 60), /truncated header/],
  ];
  for (const [name, bytes, message] of cases) assert.throws(() => decode(bytes), message, name);
  assert.throws(() => encode(riftLog([[1, 2, 3, 4]], new Map([[1, absent(0, 1)]]))), /no tick after them/);
  assert.throws(() => encode({ ...riftLog([]), flags: 16 }), /flag bits/);
  assert.throws(() => encode({ ...riftLog([]), bell: 3 }), /not a Bell descent/);
  assert.throws(() => encode({ ...riftLog([]), version: 1, stamps: new Map([[0, absent(0, 1)]]), rows: Buffer.alloc(4) }), /NFL1/);
  assert.throws(() => splitStamps(Uint8Array.of(2, 6, 1)), NflError);
});
