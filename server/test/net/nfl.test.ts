// The `.nfl` codec against the shared vectors (contract C3). game/sim/nfl.gd wrote the files
// and the values; this implementation must reproduce every one of them.

import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { CLASS_OPEN, canonicalJson, decode, encode, headerBytes, inputHash, MAX_TICKS, NflError, tickCount, validRecord, type NflLog } from "../../src/net/nfl.ts";
import { baseline, sheetHash } from "../../src/net/sheets.ts";
import { config } from "../../src/config.ts";
import { vectorFile, vectors } from "./helpers.ts";

const sha256 = (data: Uint8Array) => createHash("sha256").update(data).digest("hex");
const hex = (data: Uint8Array) => Buffer.from(data).toString("hex");

/** A version-1 log, as the slice wrote them: the v1 tests below keep their byte offsets. */
function sampleLog(players: number, rows: number[][]): NflLog {
  return {
    version: 1,
    simVersion: 2,
    seed: Buffer.alloc(32, 7),
    rift: 0,
    sheetHashes: Array.from({ length: players }, (_, slot) => Buffer.alloc(32, slot + 1)),
    rows: Buffer.from(rows.flat()),
  };
}

test("the server reads the same sim version the vectors were made with", () => {
  assert.equal(config.simVersion, vectors.simVersion);
});

for (const run of vectors.runs) {
  test(`vector ${run.file}: header, input hash, tick count and identical re-encoding`, () => {
    const bytes = vectorFile(run);
    assert.equal(bytes.length, run.fileBytes);
    const log = decode(bytes);
    assert.equal(log.simVersion, vectors.simVersion);
    assert.equal(log.sheetHashes.length, run.players);
    assert.equal(hex(log.seed), run.seed);
    assert.equal(log.rift, run.rift ?? 0);
    assert.deepEqual(log.sheetHashes.map(hex), run.sheetHashes);
    assert.equal(sha256(headerBytes(log)), run.headerHash);
    assert.equal(hex(inputHash(log)), run.result.inputHash);
    assert.equal(tickCount(log), run.result.ticks + run.result.ignoredRows);
    assert.ok(encode(log).equals(bytes), "re-encoding a decoded file gives the identical bytes");
  });

  test(`vector ${run.file}: the header's sheet hashes are those of its sheets`, () => {
    assert.deepEqual(
      run.sheets.map((id) => hex(sheetHash(baseline(id)!, vectors.simVersion))),
      run.sheetHashes,
    );
  });
}

test("every Baseline sheet's canonical JSON and hash match the vectors", () => {
  for (const [id, expected] of Object.entries(vectors.sheets)) {
    const sheet = baseline(id);
    assert.ok(sheet, id);
    assert.equal(canonicalJson(sheet), expected.canonicalJson, id);
    assert.equal(hex(sheetHash(sheet!, vectors.simVersion)), expected.sheetHash, id);
  }
});

test("canonical JSON sorts keys, escapes quotes and backslashes, and refuses what C7 forbids", () => {
  assert.equal(canonicalJson({ b: [2, "x"], a: { z: true, y: -3 } }), '{"a":{"y":-3,"z":true},"b":[2,"x"]}');
  assert.equal(canonicalJson('say "hi" \\ bye'), '"say \\"hi\\" \\\\ bye"');
  for (const bad of [1.5, null, undefined, { a: 2 ** 60 }]) assert.throws(() => canonicalJson(bad), NflError);
});

test("an empty run's input hash is the header's hash", () => {
  const log = sampleLog(2, []);
  assert.equal(hex(inputHash(log)), sha256(headerBytes(log)));
  assert.equal(encode(log).length, 44 + 64);
  assert.equal(tickCount(decode(encode(log))), 0);
});

test("the input hash chains every expanded row", () => {
  const rows = [
    [1, 2, 3, 4],
    [1, 2, 3, 4],
    [0, 0, 0, 0],
  ];
  const log = sampleLog(1, rows);
  let expected = createHash("sha256").update(headerBytes(log)).digest();
  for (const row of rows) expected = createHash("sha256").update(expected).update(Buffer.from(row)).digest();
  assert.equal(hex(inputHash(log)), hex(expected));
});

test("equal rows are run-length encoded, at most 255 to a group", () => {
  const held = [3, 64, 1, 0, 0, 0, 0, 0];
  const log = sampleLog(2, [...Array.from({ length: 300 }, () => held), [0, 0, 0, 0, 0, 0, 0, 0], held]);
  const bytes = encode(log);
  const body = bytes.subarray(44 + 64);
  assert.equal(body.length, 4 * 9);
  assert.deepEqual([body[0], body[9], body[18], body[27]], [255, 45, 1, 1]);
  const back = decode(bytes);
  assert.ok(Buffer.from(back.rows).equals(Buffer.from(log.rows)));
  assert.equal(tickCount(back), 302);
});

test("decode rejects malformed files and any class byte other than 1", () => {
  const good = encode(sampleLog(2, [[1, 2, 3, 4, 5, 6, 7, 8]]));
  const broken = (change: (bytes: Buffer) => Buffer | void): Buffer => {
    const bytes = Buffer.from(good);
    return change(bytes) ?? bytes;
  };
  const cases: [string, Buffer, RegExp][] = [
    ["wrong magic", broken((b) => void b.write("NFL3")), /not an NFL1 or NFL2 file/],
    ["shorter than a header", good.subarray(0, 20), /truncated header/],
    ["no players", broken((b) => void (b[7] = 0)), /player count/],
    ["six players", broken((b) => void (b[7] = 6)), /player count/],
    ["another tick rate", broken((b) => void (b[6] = 60)), /tick rate/],
    ["class 0 refused", broken((b) => void (b[42] = 0)), /class/],
    ["class 2 refused", broken((b) => void (b[42] = 2)), /class/],
    ["a reserved byte in use", broken((b) => void (b[43] = 1)), /reserved/],
    ["a missing sheet hash", good.subarray(0, 44 + 40), /truncated header/],
    ["a truncated group", good.subarray(0, good.length - 1), /truncated or empty group/],
    ["an empty group", broken((b) => void (b[44 + 64] = 0)), /truncated or empty group/],
    ["a move out of range", broken((b) => void (b[44 + 64 + 1] = 17)), /invalid input record/],
    ["reserved button bits", broken((b) => void (b[44 + 64 + 8] = 0x10)), /invalid input record/],
  ];
  for (const [name, bytes, message] of cases) assert.throws(() => decode(bytes), message, name);
});

test("encode always writes class byte 1 (OPEN)", () => {
  const bytes = encode(sampleLog(1, []));
  assert.equal(bytes[42], CLASS_OPEN);
});

test("no log is longer than thirty minutes", () => {
  const header = encode(sampleLog(1, []));
  const groups = Buffer.alloc((Math.floor(MAX_TICKS / 255) + 1) * 5);
  for (let at = 0; at < groups.length; at += 5) groups[at] = 255;
  assert.throws(() => decode(Buffer.concat([header, groups])), /run too long/);
  assert.throws(() => encode({ ...sampleLog(1, []), rows: Buffer.alloc((MAX_TICKS + 1) * 4) }), /run too long/);
});

test("encode refuses a log the header cannot describe", () => {
  assert.throws(() => encode(sampleLog(0, [])), NflError);
  assert.throws(() => encode(sampleLog(6, [])), NflError);
  assert.throws(() => encode({ ...sampleLog(1, []), seed: Buffer.alloc(31) }), NflError);
  assert.throws(() => encode({ ...sampleLog(2, []), rows: Buffer.alloc(7) }), NflError);
});

test("a record is valid when its move is 0 to 16 and the reserved bits are clear", () => {
  assert.ok(validRecord(Uint8Array.of(0, 0, 0, 0)));
  assert.ok(validRecord(Uint8Array.of(16, 255, 255, 0x0f)));
  assert.ok(!validRecord(Uint8Array.of(17, 0, 0, 0)));
  assert.ok(!validRecord(Uint8Array.of(0, 0, 0, 0x10)));
  assert.ok(validRecord(Uint8Array.of(99, 99, 99, 99, 1, 2, 3, 4), 4));
});
