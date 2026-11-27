import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { base58Decode, base58Encode, creationSeed, dealCharacter, dealNumbers, loadTables, Pcg32 } from "../../src/chain/deal.ts";
import { buildVectors, findProgramAddress, PROGRAM_ID, publicKeyOfSeed } from "../../scripts/deal-vectors.ts";

const VECTORS = new URL("./vectors/deal.json", import.meta.url);
const tables = loadTables();

test("PCG32 matches the reference generator", () => {
  // pcg32_srandom(42, 54), the pcg-random.org demo.
  const rng = Pcg32.seeded(42n, 54n);
  assert.deepEqual(
    Array.from({ length: 6 }, () => rng.next()),
    [0xa15c02b7, 0x7b47f409, 0xba1d3330, 0x83d2f293, 0xbfa4784b, 0xcbed606e],
  );
});

test("the committed vectors are what the TypeScript deal writes today", () => {
  assert.equal(readFileSync(VECTORS, "utf8").replace(/\r\n/g, "\n"), buildVectors());
});

test("every case goes from the owner's key to its deal", () => {
  const v = JSON.parse(readFileSync(VECTORS, "utf8"));
  const program = base58Decode(PROGRAM_ID);
  assert.ok(v.cases.length >= 20);
  for (const c of v.cases) {
    const owner = publicKeyOfSeed(Buffer.from(c.ownerSeed, "hex"));
    assert.equal(base58Encode(owner), c.owner);
    const index = Buffer.alloc(4);
    const asset = findProgramAddress([Buffer.from("asset"), owner, index], program);
    assert.equal(base58Encode(asset), c.asset);
    assert.equal(base58Decode(c.asset).toString("hex"), asset.toString("hex"));
    const seed = creationSeed(asset, Buffer.from(c.slotHash, "hex"));
    assert.equal(seed.toString("hex"), c.creationSeed);
    const deal = dealCharacter(seed, tables);
    assert.deepEqual(deal, c.deal);
    assert.deepEqual(dealNumbers(deal, tables), c.account);
  }
});

test("every deal spends 900 bp, with BON at least 10 and an edge of 10 to 19", () => {
  const bp = new Map(tables.stats.map((s) => [s.code, s.bp]));
  const cap = new Map(tables.stats.map((s) => [s.code, s.cap]));
  for (let i = 0; i < 2_000; i++) {
    const seed = createHash("sha256").update(`ts property ${i}`).digest();
    const d = dealCharacter(seed, tables);
    const total = Object.entries(d.stats).reduce((sum, [code, points]) => sum + points * bp.get(code)!, 0);
    assert.equal(total, 900, `seed ${i}`);
    assert.ok(d.stats.BON >= 10, `seed ${i}`);
    const edge = d.stats.STR + Math.max(d.stats.CUT ?? 0, d.stats.WGT ?? 0);
    assert.ok(edge >= 10 && edge <= 19, `seed ${i}: edge ${edge}`);
    for (const [code, points] of Object.entries(d.stats)) assert.ok(points <= cap.get(code)!, `seed ${i}: ${code}`);
    assert.notEqual(d.talents[0], d.talents[1]);
  }
});
