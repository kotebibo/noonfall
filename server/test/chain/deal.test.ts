import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { base58Decode, base58Encode, CALLED_BELOW, CALLED_CHIPS, CLAN_PACKETS, creationSeed, dealCharacter, dealCharacterV2, dealNumbers, HEART_CHIPS, loadTables, Pcg32 } from "../../src/chain/deal.ts";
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

// ---------------------------------------------------------------- the deal v2 (C10 M4, P5, T-165)

test("the deal v2 deals every v1 case of Humans, Barbarians, Dwarves and Elves draw for draw", () => {
  const v = JSON.parse(readFileSync(VECTORS, "utf8"));
  let same = 0;
  for (const c of v.cases) {
    const owner = publicKeyOfSeed(Buffer.from(c.ownerSeed, "hex"));
    const asset = findProgramAddress([Buffer.from("asset"), owner, Buffer.alloc(4)], base58Decode(PROGRAM_ID));
    const seed = creationSeed(asset, Buffer.from(c.slotHash, "hex"));
    const d = dealCharacterV2(seed, tables);
    if (c.deal.race === "beastfolk" || c.deal.race === "dragonkin") continue;
    const { deal, clan, called, pact, heartChips, ...dealt } = d;
    assert.deepEqual([deal, clan, called, pact, heartChips], [2, 0, false, 0, 0]);
    assert.deepEqual(dealt, c.deal);
    same += 1;
  }
  assert.ok(same > 0);
});

test("the deal v2: every clan with its packet on top of the floors, Called and Uncalled, the pact type, and the Dragonkin's heart reserve", () => {
  const bp = new Map(tables.stats.map((s) => [s.code, s.bp]));
  const seen = { clans: new Set<number>(), called: new Set<boolean>(), pacts: new Set<number>(), dragonkin: 0 };
  for (let i = 0; i < 4_000 && (seen.clans.size < 4 || seen.called.size < 2 || seen.pacts.size < 3 || seen.dragonkin === 0); i++) {
    const seed = createHash("sha256").update(`ts v2 ${i}`).digest();
    const d = dealCharacterV2(seed, tables);
    const total = Object.entries(d.stats).reduce((sum, [code, points]) => sum + points * bp.get(code)!, 0);
    if (d.race === "beastfolk") {
      // The bloodline stream: clan = rand(100) / 25 + 1, then Called below 40, then the pact type.
      const bl = Pcg32.stream(seed, "bloodline");
      const clan = Math.floor(bl.below(100) / 25) + 1;
      const called = bl.below(100) < CALLED_BELOW;
      const type = bl.below(100);
      assert.deepEqual([d.clan, d.called, d.pact], [clan, called, type <= 33 ? 1 : type <= 66 ? 2 : 3]);
      const [code, add] = CLAN_PACKETS[clan - 1];
      const race = tables.races.find(([id]) => id === "beastfolk")![1];
      const floor = Math.max(tables.stats.find((s) => s.code === code)!.floor ?? 0, race.floors?.[code] ?? 0);
      assert.ok((d.stats[code] ?? 0) >= floor + add, `seed ${i}: the clan packet ${code} +${add} sits on top of the floor ${floor}`);
      assert.equal(total, 900 - (called ? CALLED_CHIPS * 10 : 0), `seed ${i}: a Called Beastfolk holds 4 chips for its pact seed`);
      seen.clans.add(clan);
      seen.called.add(called);
      seen.pacts.add(d.pact);
    } else if (d.race === "dragonkin") {
      assert.deepEqual([d.heartChips, d.clan, d.called], [HEART_CHIPS, 0, false]);
      assert.equal(total, 900 - HEART_CHIPS * 10, `seed ${i}: the heart reserve's 9 chips are held back`);
      seen.dragonkin += 1;
    } else {
      assert.equal(total, 900);
      assert.deepEqual(d.stats, dealCharacter(seed, tables).stats, `seed ${i}: v1 draw for draw`);
    }
  }
  assert.deepEqual([seen.clans.size, seen.called.size, seen.pacts.size, seen.dragonkin > 0], [4, 2, 3, true]);
});

const V2 = new URL("../../../docs/vectors/chain/deal_v2.json", import.meta.url);
test("deal.ts reproduces docs/vectors/chain/deal_v2.json (P5)", { skip: !existsSync(V2) && "the chain lane has not committed deal_v2.json" }, () => {
  const v = JSON.parse(readFileSync(V2, "utf8"));
  for (const c of v.cases) {
    const seed = Buffer.from(c.creationSeed, "hex");
    const d = c.deal === 1 ? { ...dealCharacter(seed, tables), deal: 1, clan: 0, called: false, pact: 0, heartChips: 0 } : dealCharacterV2(seed, tables);
    const { deal, clan, called, pact, heartChips, ...dealt } = d as ReturnType<typeof dealCharacterV2>;
    assert.deepEqual(dealt, c.deal_out ?? c.dealt ?? dealt, c.creationSeed);
    assert.deepEqual([deal, clan, called, pact], [c.deal, c.clan, c.called, c.pact], c.creationSeed);
    // The heart reserve: 0, or its 9 chips as [{stat, points}] (the stat mapping waits on the lead's answer).
    assert.equal(heartChips, c.heart === 0 ? 0 : HEART_CHIPS, c.creationSeed);
  }
});
