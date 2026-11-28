import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { config } from "../../src/config.ts";
import { BellBook } from "../../src/net/bells.ts";
import { RunStore, type RunRecord } from "../../src/net/runs.ts";
import { floorSeed, offeringOpening, practiceSeed, serverBellSeed, stelePick } from "../../src/net/seeds.ts";
import { openingRefusal, type ResimResult } from "../../src/net/verify.ts";
import type { FinishedRun } from "../../src/net/relay.ts";
import { installTestSeam, resetTestSeam, tempDir } from "./helpers.ts";

test("Stele pick follows the C12 M4 worked example and weight boundaries", () => {
  const eligible = [{ number: 3, id: "sanguine_bastion" }, { number: 4, id: "verdigris_shaft" }, { number: 5, id: "iron_barrow" }];
  const favours = "iron_barrow";
  assert.equal(stelePick(1234567, eligible, favours), 2);
  for (let u = 0; u < 90; u++) assert.equal(stelePick(u, eligible, favours), u < 10 ? 0 : u < 20 ? 1 : 2);
  assert.equal(stelePick(0, [], favours), -1);
});

test("Stele redraw matches the Bell record and a forged opening is refused", () => {
  installTestSeam();
  try {
    const bell = 987654;
    const book = new BellBook({ dir: tempDir(), wall: () => bell * 1800000 });
    const record = book.record(bell)!;
    const redraw = offeringOpening(floorSeed(serverBellSeed(bell), 1), 1, record.riftCooldown, "rimehollow")!;
    assert.ok(redraw);
    const run = { bell, floor: 1 } as FinishedRun;
    const result = { stele: { slot: 0, tick: 1, favours: "rimehollow" }, opening: { rift: redraw.rift, quakeTick: redraw.quakeTick } } as ResimResult;
    assert.equal(openingRefusal(run, result, book), undefined);
    assert.match(openingRefusal(run, { ...result, opening: { rift: "forged", quakeTick: redraw.quakeTick } }, book) ?? "", /opening/);
  } finally { resetTestSeam(); }
});

test("practice seed uses the public weekly domain", () => {
  assert.equal(practiceSeed(3, 2939).toString("hex"), createHash("sha256").update("noonfall-practice:3:2939", "ascii").digest("hex"));
});

test("only verified, unstaked ladder clears are counted once", () => {
  const store = new RunStore(tempDir());
  const run = { id: "0000000000000001", room: "TEST", status: "verified", rift: 3, ladder: true, practice: false, seed: "", players: [{ slot: 0, name: "A", character: "a", wallet: "w" }], sheets: [], startedAt: new Date().toISOString(), result: { outcome: "clear", ticks: 10, deaths: 0, bossHp: 0, clearTick: 9 } } as RunRecord;
  store.save(run);
  store.save(run);
  assert.equal(store.ladderClears().length, 1);
  assert.equal(store.ladderClearCount("a"), 1);
  assert.equal(store.ladderClearCount("other"), 0);
  store.update(run.id, { status: "rejected" });
  assert.equal(store.ladderClears().length, 0);
  assert.equal(store.ladderClearCount("a"), 0);
});
