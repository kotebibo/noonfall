// T-066: Character v2 and DescentRecord v2 on the server (C5, C9, C10 and C11 as amended for M2),
// on the fake chain running the M2 build: the v2 bytes in the view and the sheet, the migration
// the hooks send before a descent, a Bell descent's record with a portal, a curse and a rift, what
// the builder drops rather than send a record the program refuses for ever, and the death causes
// of traps and field effects.

import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import { Keypair, PublicKey } from "@solana/web3.js";
import { sheetHash } from "../../src/net/sheets.ts";
import { catalogue, ratedGrade } from "../../src/chain/catalogue.ts";
import { beginDescent, onRunVerified, useChain } from "../../src/chain/hooks.ts";
import {
  CHARACTER_V1_SIZE,
  CHARACTER_V2_SIZE,
  FIELD_BASE,
  TRAP_BASE,
  characterAddress,
  decodeAccount,
  encodeAccount,
  zeroAccount,
} from "../../src/chain/layout.ts";
import { buildDescentRecord, causeNumber } from "../../src/chain/records.ts";
import { causeId, decodeCharacter, sheetOf } from "../../src/chain/sheet.ts";
import { character, funded, levelTwo, patch, runId, withServer, world } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

const BELL = 987_654;
const rimehollow = () => catalogue().riftById.get("rimehollow")!;

function bellRun(id: string, assets: string[], owners: Keypair[], delvers: unknown[], over: Record<string, unknown> = {}) {
  return {
    runId: id, room: "BELL", ranks: false, practice: false, rift: 0, bell: BELL, bellOffset: 7_200, floor: 1,
    players: assets.map((character, slot) => ({ slot, name: `p${slot}`, character, wallet: owners[slot].publicKey.toBase58() })),
    sheets: [], outcome: "noonfall", ticks: 14_400, clearTick: 0, deaths: 0,
    inputHash: "ab".repeat(32), stateHash: "cd".repeat(32), seed: "07".repeat(32), delvers, items: [], ...over,
  };
}

const delver = (slot: number, asset: string, over: Record<string, unknown> = {}) => ({
  slot, asset, xpGained: 0, xp: 0, level: 1, firstKills: [], essences: [], alive: true, death: null, portals: [], curses: 0, rifts: [], ...over,
});

test("a Character decodes at 440 bytes (v1, version 0) and at 600 (v2), and encodes back to its own size", () => {
  const v1 = encodeAccount("Character", { ...zeroAccount("Character"), state: 2, level: 3 });
  assert.equal(v1.length, CHARACTER_V1_SIZE);
  const read1 = decodeAccount("Character", v1);
  assert.equal(read1.version, 0);
  assert.equal(read1.curse_stacks, 0);
  assert.deepEqual(read1.rift_bells, new Array(32).fill(0));

  const rift_bells = new Array(32).fill(0);
  rift_bells[1] = BELL;
  const v2 = encodeAccount("Character", { ...zeroAccount("Character"), version: 2, first_portals: 0b101, curse_stacks: 22, last_bell: BELL, rift_bells });
  assert.equal(v2.length, CHARACTER_V2_SIZE);
  // C10 M2 offsets: version 440, first_portals 441, curse_stacks 443, last_bell 444, rift_bells 448.
  assert.equal(v2[440], 2);
  assert.equal(v2.readUInt16LE(441), 0b101);
  assert.equal(v2[443], 22);
  assert.equal(v2.readUInt32LE(444), BELL);
  assert.equal(v2.readUInt32LE(448 + 4), BELL);
  assert.deepEqual(v2.subarray(576), Buffer.alloc(24));
  assert.deepEqual(encodeAccount("Character", decodeAccount("Character", v2)), v2);
  assert.deepEqual(encodeAccount("Character", decodeAccount("Character", v1)), v1);
});

test("the view and the sheet carry curses, portals and rift Bells only when they are set (C9 M2, C10 M2)", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  let view = await w.svc.view(asset);
  assert.deepEqual([view.version, view.curses, view.portals, view.riftBells, view.lastBell], [2, 0, [], {}, 0]);
  const plain = view.sheet;
  for (const key of ["curses", "portals", "riftBells"]) assert.ok(!(key in plain), `${key} is omitted when empty`);

  const rift_bells = new Array(32).fill(0);
  rift_bells[rimehollow().number] = BELL;
  patch(w.fake, asset, { first_portals: 0b1 | (1 << 10), curse_stacks: 17, last_bell: BELL, rift_bells });
  view = await w.svc.view(asset);
  assert.deepEqual([view.curses, view.portals, view.riftBells, view.lastBell], [17, [1], { rimehollow: BELL }, BELL]);
  // The sheet lists floors 1 to 10 only (bit 10, the Undercroft's door, is not a floor).
  assert.equal(view.sheet.curses, 17);
  assert.deepEqual(view.sheet.portals, [1]);
  assert.deepEqual(view.sheet.riftBells, { rimehollow: BELL });
  assert.notEqual(view.sheetHash, sheetHash(plain).toString("hex"));
  // Stacks under 15 fade at Noonfall: a sheet never carries them.
  patch(w.fake, asset, { curse_stacks: 9 });
  assert.ok(!("curses" in (await w.svc.view(asset)).sheet));

  // A v1 account shows version 1 and nothing new; its sheet is the M1 sheet.
  patch(w.fake, asset, { version: 0 });
  const raw = (await w.fake.getAccount(characterAddress(w.fake.programId, new PublicKey(asset))))!;
  assert.equal(raw.length, CHARACTER_V1_SIZE);
  view = await w.svc.view(asset);
  assert.deepEqual([view.version, view.curses, view.portals, view.riftBells, view.lastBell], [1, 0, [], {}, 0]);
  assert.deepEqual(view.sheet, plain);
});

test("beginDescent migrates a v1 character first (the authority pays 1,113,600), then locks the party", async () => {
  const w = world();
  const [a, b] = [funded(w.fake), funded(w.fake)];
  const assets = [await character(w, a), await character(w, b, "alive", "striker", "Orrin")];
  patch(w.fake, assets[0], { version: 0 });
  const before = await w.fake.balance(w.fake.authority);
  const sent = w.fake.history.length;
  await beginDescent({ runId: runId(21), bell: BELL, floor: 1, characters: assets });
  assert.deepEqual(w.fake.history.slice(sent).map((h) => h.instructions), [["migrate_character"], ["begin_descent", "begin_descent"]]);
  assert.equal(before - (await w.fake.balance(w.fake.authority)), 1_113_600n);
  for (const asset of assets) {
    const data = (await w.fake.getAccount(characterAddress(w.fake.programId, new PublicKey(asset))))!;
    assert.equal(data.length, CHARACTER_V2_SIZE);
    assert.equal((await w.svc.view(asset)).state, "descent");
  }
  // A lock without a migration to do sends none.
  const c = await character(w, funded(w.fake), "alive", "ranger", "Wren");
  const again = w.fake.history.length;
  await beginDescent({ runId: runId(22), bell: BELL, floor: 1, characters: [c] });
  assert.deepEqual(w.fake.history.slice(again).map((h) => h.instructions), [["begin_descent"]]);
});

test("a concurrent migration does not skip other v1 characters in the same batch", async () => {
  const w = world();
  const assets = [
    await character(w, funded(w.fake)),
    await character(w, funded(w.fake), "alive", "striker", "Orrin"),
  ];
  for (const asset of assets) patch(w.fake, asset, { version: 0 });

  const send = w.fake.send.bind(w.fake);
  let raced = false;
  w.fake.send = async (instructions, options) => {
    if (!raced && instructions.length === 2) {
      raced = true;
      await send([instructions[0]], options);
    }
    return send(instructions, options);
  };

  await beginDescent({ runId: runId(23), bell: BELL, floor: 1, characters: assets });
  assert.equal(raced, true);
  for (const asset of assets) {
    const view = await w.svc.view(asset);
    assert.deepEqual([view.version, view.state], [2, "descent"]);
  }
});

test("a Bell descent is written with its Bell, a first portal, curses and the rift it entered", async () => {
  const w = world();
  const owners = [funded(w.fake), funded(w.fake)];
  const assets = [await character(w, owners[0]), await character(w, owners[1], "alive", "ranger", "Orrin")];
  const id = runId(31);
  await beginDescent({ runId: id, bell: BELL, floor: 1, characters: assets });
  const delvers = [
    delver(0, assets[0], { xpGained: 3 + 2, xp: 5, level: 2, firstKills: ["goblin"], portals: [1], curses: 16, rifts: ["rimehollow"] }),
    delver(1, assets[1], { alive: false, death: { tick: 9_000, cause: "spike_plate" }, curses: 21 }),
  ];
  const signatures = await onRunVerified(bellRun(id, assets, owners, delvers));
  assert.ok(signatures.length >= 1);
  const [x, y] = await Promise.all(assets.map((asset) => w.svc.view(asset)));
  assert.equal(x.state, "alive");
  assert.deepEqual([x.level, x.bellsEntered, x.lastBell, x.deepestFloor, x.curses], [2, 1, BELL, 1, 16]);
  assert.deepEqual(x.portals, [1]);
  assert.deepEqual(x.riftBells, { rimehollow: BELL });
  assert.equal(x.sheet.curses, 16);
  assert.deepEqual(x.sheet.riftBells, { rimehollow: BELL });
  // The dead keep their stacks; a trap's death cause is 32,768 + its number and reads back as its id.
  assert.equal(y.state, "dead");
  assert.deepEqual([y.curses, y.bellsEntered, y.death.cause], [21, 1, "spike_plate"]);
  assert.equal((await w.svc.account(new PublicKey(assets[1])))!.death_cause, TRAP_BASE + catalogue().trapById.get("spike_plate")!.number);
  // A retry changes nothing: neither character is locked by this run any more.
  assert.deepEqual(await onRunVerified(bellRun(id, assets, owners, delvers)), []);
  // The epitaph names the trap.
  await withServer(async (call) => {
    const meta = await call("GET", `/api/characters/${assets[1]}/metadata.json`);
    assert.deepEqual(meta.body.attributes.find((t: { trait_type: string }) => t.trait_type === "Fell to"), { trait_type: "Fell to", value: "Spike Plate" });
  });
});

test("onRunVerified migrates a character locked before the upgrade, then records it", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  const id = runId(41);
  await beginDescent({ runId: id, rift: 2, characters: [asset] });
  patch(w.fake, asset, { version: 0 }); // the lock milestone 1's program wrote
  const sent = w.fake.history.length;
  await onRunVerified({ ...bellRun(id, [asset], [owner], [delver(0, asset, { xpGained: 3, xp: 3, level: 2 })]), rift: 2, bell: 0, floor: 0 });
  assert.deepEqual(w.fake.history.slice(sent).map((h) => h.instructions), [["migrate_character"], ["record_descent"]]);
  const view = await w.svc.view(asset);
  assert.deepEqual([view.version, view.state, view.level, view.bellsEntered], [2, "alive", 2, 0]);
});

test("the builder never sends what the program refuses for ever: a stale Bell, a portal twice, odd curses, a rift too soon", () => {
  const w = world();
  const cat = catalogue();
  const rift_bells = new Array(32).fill(0);
  rift_bells[rimehollow().number] = BELL - 2;
  const account = decodeCharacter(encodeAccount("Character", {
    ...zeroAccount("Character"), asset: Keypair.generate().publicKey, state: 3, level: 1, version: 2, first_portals: 0b1, last_bell: BELL, rift_bells,
  }, w.fake.features));
  const id = runId(51);
  const base = delver(0, account.asset.toBase58());

  // The same Bell again: written as a descent outside a Bell, and the rifts go with it.
  let built = buildDescentRecord(id, "ab".repeat(32), { rift: 0, bell: BELL, floor: 1 }, { ...base, rifts: ["rimehollow"] }, account, cat);
  assert.deepEqual([built.record.bell_id, [...built.record.rifts]], [0, []]);
  assert.ok(built.dropped.some((d) => /not after the last Bell/.test(d)));
  assert.ok(built.dropped.some((d) => /outside a Bell/.test(d)));

  // A later Bell: floor 1's portal is already on the account, floor 2's is new; 14 stacks fade,
  // 33 are capped at 30; the Rimehollow was entered 3 Bells ago.
  built = buildDescentRecord(id, "ab".repeat(32), { rift: 0, bell: BELL + 1, floor: 2 }, { ...base, portals: [1, 2, 11], curses: 14, rifts: ["rimehollow", "nowhere"] }, account, cat);
  assert.equal(built.record.bell_id, BELL + 1);
  assert.equal(built.record.floor, 2);
  assert.equal(built.record.portals, 0b10);
  assert.equal(built.record.curses, 0);
  assert.deepEqual([...built.record.rifts], []);
  for (const why of [/first portal of floor 1 is already/, /floor 11 is not a floor/, /curses 14/, /fewer than 4 Bells ago/, /nowhere has no rift number/]) {
    assert.ok(built.dropped.some((d) => why.test(d)), String(why));
  }
  assert.equal(buildDescentRecord(id, "ab".repeat(32), { rift: 0, bell: BELL + 2, floor: 1 }, { ...base, curses: 33 }, account, cat).record.curses, 30);
  // From BELL - 2 + 4 the Rimehollow is open to it again; the same rift twice is dropped once.
  built = buildDescentRecord(id, "ab".repeat(32), { rift: 0, bell: BELL + 2, floor: 1 }, { ...base, rifts: ["rimehollow", "rimehollow"] }, account, cat);
  assert.deepEqual([...built.record.rifts], [rimehollow().number]);
  assert.equal(built.dropped.length, 1);
  // A rift run sends no Bell and takes its floor from rifts.json.
  built = buildDescentRecord(id, "ab".repeat(32), 2, base, account, cat);
  assert.deepEqual([built.record.bell_id, built.record.floor], [0, cat.rifts.get(2)!.floor]);
});

test("death causes: monsters by number, trap n at 32,768 + n, field effect n at 49,152 + n, and back", () => {
  const cat = catalogue();
  assert.equal(causeNumber("razorhound", cat), cat.monsterById.get("razorhound")!.number);
  for (const [id, trap] of cat.trapById) {
    assert.equal(causeNumber(id, cat), TRAP_BASE + trap.number);
    assert.equal(causeId(TRAP_BASE + trap.number, cat), id);
  }
  for (const [id, field] of cat.fieldById) {
    assert.equal(causeNumber(id, cat), FIELD_BASE + field.number);
    assert.equal(causeId(FIELD_BASE + field.number, cat), id);
  }
  assert.equal(causeNumber("hypothermia", cat), FIELD_BASE + 1);
  assert.equal(causeNumber("a falling star", cat), 0);
  assert.equal(causeId(0, cat), "unknown");
  assert.equal(causeId(65_281, cat), "unknown", "the city's causes arrive with M3");
});

test("an essence's rated grade from essences.json wins over the kind rule (C7 M2)", () => {
  assert.equal(ratedGrade("warden", 8), 6);
  assert.equal(ratedGrade("normal", 9, 5), 5, "the Vampire's band II rating");
  assert.equal(ratedGrade("normal", 6, 7), 6, "a rating worse than the print is ignored");
  assert.equal(ratedGrade("lord", 3, 0), 1, "a rating of 0 is ignored");
});

test("sheetOf leaves a level-2 sheet with no M2 state exactly as milestone 1 wrote it", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  levelTwo(w.fake, asset);
  const account = (await w.svc.account(new PublicKey(asset)))!;
  const sheet = sheetOf(account);
  patch(w.fake, asset, { version: 0 });
  assert.deepEqual(sheetOf((await w.svc.account(new PublicKey(asset)))!), sheet);
});
