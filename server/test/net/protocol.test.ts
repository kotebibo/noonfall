// The frames and control messages of contract C4. The byte strings below are also checked by
// game/net/tests/net_tests.gd, so the two implementations cannot drift apart unnoticed.

import assert from "node:assert/strict";
import { test } from "node:test";
import { decodeClientFrame, decodeTick, encodeHash, encodeInput, encodeMessage, encodeTick, parseClientMessage, ProtocolError } from "../../src/net/protocol.ts";

const INPUT_HEX = "010403020105c8810a"; // tick 0x01020304, record 05 c8 81 0a
const HASH_HEX = "021e00000079d2d2444ebb6da1"; // tick 30
const TICK_HEX = "03070000000102030410ffff0f02"; // tick 7, two players, slot 1 substituted

const bytes = (hex: string) => Buffer.from(hex, "hex");

test("INPUT round trip", () => {
  const frame = encodeInput(0x01020304, Uint8Array.of(5, 200, 0x81, 0x0a));
  assert.equal(frame.toString("hex"), INPUT_HEX);
  assert.deepEqual(decodeClientFrame(frame), { type: "input", tick: 0x01020304, record: Buffer.of(5, 200, 0x81, 0x0a) });
});

test("HASH round trip carries the first 8 bytes of the state hash", () => {
  const frame = encodeHash(30, "79d2d2444ebb6da1a6d6da62b3683a4a");
  assert.equal(frame.toString("hex"), HASH_HEX);
  assert.deepEqual(decodeClientFrame(frame), { type: "hash", tick: 30, hash: "79d2d2444ebb6da1" });
});

test("TICK round trip", () => {
  const row = Uint8Array.of(1, 2, 3, 4, 16, 255, 255, 15);
  const frame = encodeTick(7, row, 0b10);
  assert.equal(frame.toString("hex"), TICK_HEX);
  assert.deepEqual(decodeTick(frame, 2), { tick: 7, row: Buffer.from(row), mask: 0b10, salt: undefined, stamps: Buffer.alloc(0) });
  assert.equal(encodeTick(1, new Uint8Array(20), 0).length, 6 + 4 * 5);
});

/** The same tick salted and stamped (C4, C13); game/net/tests/net_tests.gd checks the same bytes. */
const STAMPED_TICK_HEX = "03070000000102030410ffff0fc2fff141ad02030201010206010000502f1a";

test("a salted, stamped TICK frame round-trips (C4 and C13 as amended for M2)", () => {
  const row = Uint8Array.of(1, 2, 3, 4, 16, 255, 255, 15);
  const absent = Buffer.from("03020101", "hex");
  const roll = Buffer.from("0206010000502f1a", "hex");
  const frame = encodeTick(7, row, 0b10, Buffer.from("fff141ad", "hex"), [absent, roll]);
  assert.equal(frame.toString("hex"), STAMPED_TICK_HEX);
  const back = decodeTick(frame, 2);
  assert.equal(back.mask, 0b10);
  assert.equal(back.salt?.toString("hex"), "fff141ad");
  assert.equal(back.stamps.toString("hex"), "030201010206010000502f1a");
  assert.equal(encodeTick(1, new Uint8Array(20), 0, Buffer.alloc(4)).length, 6 + 20 + 4, "plus 4 with a salt");
  for (const bad of [
    STAMPED_TICK_HEX.slice(0, -2),
    STAMPED_TICK_HEX.replace("02030201010206", "02030201010906"),
    STAMPED_TICK_HEX + "00",
    "03070000000102030410ffff0f42fff1",
    "03070000000102030410ffff0f8200",
    "03070000000102030410ffff0f22",
    "03070000000102030410ffff0f820104fff141ad",
  ]) {
    assert.throws(() => decodeTick(Buffer.from(bad, "hex"), 2), ProtocolError, bad);
  }
});

test("claim messages are parsed to the fields C4 names", () => {
  assert.deepEqual(parseClientMessage('{"t":"claim","kind":"warden","rift":1,"opening":0,"tick":9031,"extra":1}'), { t: "claim", kind: "warden", rift: 1, opening: 0, tick: 9031 });
  for (const bad of ['{"t":"claim","kind":"relic","rift":1,"opening":0,"tick":1}', '{"t":"claim","kind":"warden","rift":0,"opening":0,"tick":1}', '{"t":"claim","kind":"warden","rift":1,"opening":256,"tick":1}', '{"t":"claim","kind":"warden","rift":1,"opening":0}']) {
    assert.throws(() => parseClientMessage(bad), ProtocolError, bad);
  }
});

test("a decoded frame does not alias the socket's buffer", () => {
  const wire = bytes(INPUT_HEX);
  const frame = decodeClientFrame(wire);
  wire.fill(0);
  assert.deepEqual(frame, { type: "input", tick: 0x01020304, record: Buffer.of(5, 200, 0x81, 0x0a) });
});

test("bad client frames are rejected", () => {
  const cases: [string, string][] = [
    ["empty", ""],
    ["unknown type", "0900000000"],
    ["a TICK sent by a client", TICK_HEX],
    ["INPUT too short", INPUT_HEX.slice(0, -2)],
    ["INPUT too long", `${INPUT_HEX}00`],
    ["INPUT with move 17", "010100000011000000"],
    ["INPUT with reserved bits", "010100000000000010"],
    ["HASH too short", HASH_HEX.slice(0, -2)],
    ["HASH too long", `${HASH_HEX}00`],
    ["HASH for tick 0", "02000000000000000000000000"],
    ["HASH past thirty minutes", "02ffffffff0000000000000000"],
  ];
  for (const [name, hex] of cases) assert.throws(() => decodeClientFrame(bytes(hex)), ProtocolError, name);
});

test("bad TICK frames are rejected", () => {
  assert.throws(() => decodeTick(bytes(TICK_HEX), 3), ProtocolError, "wrong size for the party");
  assert.throws(() => decodeTick(bytes(INPUT_HEX), 1), ProtocolError, "wrong type");
  assert.throws(() => decodeTick(bytes("03070000001102030400"), 1), ProtocolError, "invalid record");
  assert.throws(() => decodeTick(bytes("03070000000102030402"), 1), ProtocolError, "mask names slot 1 of a solo run");
});

test("control messages from a client parse to exactly the fields of C4", () => {
  assert.deepEqual(parseClientMessage('{"t":"ready","ready":false,"extra":1}'), { t: "ready", ready: false });
  assert.deepEqual(parseClientMessage('{"t":"start"}'), { t: "start" });
  assert.deepEqual(parseClientMessage('{"t":"over","tick":1234,"outcome":"clear"}'), { t: "over", tick: 1234, outcome: "clear" });
  assert.equal(encodeMessage({ t: "desync", tick: 900 }), '{"t":"desync","tick":900}');
  assert.equal(encodeMessage({ t: "refused", reason: "character already in a descent" }), '{"t":"refused","reason":"character already in a descent"}');
});

test("the kit message is refused: characters replace kits (C4, 2026-11-27)", () => {
  assert.throws(() => parseClientMessage('{"t":"kit","kit":"striker"}'), ProtocolError);
});

test("bad control messages are rejected", () => {
  const cases = [
    "not json",
    "[]",
    "null",
    '"start"',
    "{}",
    '{"t":"hello","room":"ABCD","slot":0}',
    '{"t":"ready","ready":1}',
    '{"t":"over","tick":0,"outcome":"clear"}',
    '{"t":"over","tick":12.5,"outcome":"clear"}',
    '{"t":"over","tick":"12","outcome":"clear"}',
    '{"t":"over","tick":54001,"outcome":"clear"}',
    '{"t":"over","tick":12,"outcome":"running"}',
    '{"t":"over","tick":12}',
  ];
  for (const text of cases) assert.throws(() => parseClientMessage(text), ProtocolError, text);
});
