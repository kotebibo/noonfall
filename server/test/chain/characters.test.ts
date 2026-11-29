// The chain routes and hooks of contract C5 for characters, end to end on the fake chain: every
// transaction the server builds is signed by a test wallet and run by the fake program, and every
// view is read back from the account bytes.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { afterEach, test } from "node:test";
import { Keypair, PublicKey, SystemInstruction, Transaction } from "@solana/web3.js";
import { canonicalJson } from "../../src/net/nfl.ts";
import { sheetHash } from "../../src/net/sheets.ts";
import { catalogue } from "../../src/chain/catalogue.ts";
import { ChainRefusal } from "../../src/chain/characters.ts";
import { Sessions } from "../../src/chain/sessions.ts";
import { useChain, sessionWallet, checkCharacter, beginDescent, onRunVerified, onRunVoid, chain, purseLamports } from "../../src/chain/hooks.ts";
import {
  CHARACTER_SIZE,
  CHARACTER_STATE_OFFSET,
  WALLET_RECORD_SIZE,
  assetAddress,
  characterAddress,
  descentIdOf,
  encodeAccount,
  levelForXp,
  purseAddress,
  runIdOf,
  walletRecordAddress,
  zeroAccount,
} from "../../src/chain/layout.ts";
import { decodeCharacter, sheetOf } from "../../src/chain/sheet.ts";
import { character, funded, levelTwo, patch, runId, signAndSend, signIn, withServer, world } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

const VECTORS = JSON.parse(readFileSync(new URL("../../../docs/vectors/vectors.json", import.meta.url), "utf8")) as {
  sheets: Record<string, { canonicalJson: string; sheetHash: string }>;
};

const emptyPurse = (program: PublicKey, owner: PublicKey) => ({
  address: purseAddress(program, owner).toBase58(), lamports: "0", mints: 0,
});

test("a wallet funds its own purse with an unsigned transfer and the views read the balance", async () => {
  const w = world();
  const owner = funded(w.fake);
  const stranger = funded(w.fake);
  const wallet = owner.publicKey.toBase58();
  const path = `/api/wallets/${wallet}`;
  const purse = purseAddress(w.fake.programId, owner.publicKey);
  await withServer(async (call) => {
    assert.deepEqual((await call("GET", path)).body.purse, emptyPurse(w.fake.programId, owner.publicKey));
    for (const lamports of [undefined, "50000000", 0, -1, 1.5, 2 ** 53]) {
      assert.equal((await call("POST", `${path}/purse`, { lamports })).status, 400);
    }
    assert.equal((await call("POST", "/api/wallets/not-a-key/purse", { lamports: 50_000_000 })).status, 400);
    assert.equal((await call("POST", `${path}/purse/withdraw`, { lamports: 1 })).status, 404);

    const fundedPurse = await call("POST", `${path}/purse`, { lamports: 50_000_000 });
    assert.equal(fundedPurse.status, 200);
    const tx = Transaction.from(Buffer.from(fundedPurse.body.transaction, "base64"));
    assert.ok(tx.feePayer?.equals(owner.publicKey));
    assert.equal(tx.signatures.length, 1);
    assert.equal(tx.signatures[0].signature, null);
    assert.equal(tx.instructions.length, 1);
    const transfer = SystemInstruction.decodeTransfer(tx.instructions[0]);
    assert.ok(transfer.fromPubkey.equals(owner.publicKey));
    assert.ok(transfer.toPubkey.equals(purse));
    assert.equal(transfer.lamports, 50_000_000n);
    assert.equal(await purseLamports(wallet), 0, "building a transaction spends nothing");
    await assert.rejects(signAndSend(w.fake, fundedPurse.body.transaction, stranger), /unknown signer/);
    await signAndSend(w.fake, fundedPurse.body.transaction, owner);
    assert.equal(await purseLamports(wallet), 50_000_000);
    assert.deepEqual((await call("GET", path)).body.purse, { address: purse.toBase58(), lamports: "50000000", mints: 7 });
  });
});

test("the account layouts are the sizes and offsets of C10", () => {
  const character = encodeAccount("Character", { ...zeroAccount("Character"), state: 3 });
  assert.equal(character.length, CHARACTER_SIZE);
  assert.equal(character[CHARACTER_STATE_OFFSET], 3);
  assert.equal(encodeAccount("WalletRecord", zeroAccount("WalletRecord")).length, WALLET_RECORD_SIZE);
  // death_cause at 405 and bump at 407, as the table says.
  const c = { ...zeroAccount("Character"), death_cause: 0x1234, bump: 0xab };
  const bytes = encodeAccount("Character", c);
  assert.equal(bytes.readUInt16LE(405), 0x1234);
  assert.equal(bytes[407], 0xab);
  assert.equal(descentIdOf("0100000000000000"), 1n);
  assert.equal(runIdOf(descentIdOf("5be1f00dc0ffee42")), "5be1f00dc0ffee42");
  assert.deepEqual([0, 2, 3, 8, 9, 22, 549, 550, 9999].map(levelForXp), [1, 1, 2, 2, 3, 4, 9, 10, 10]);
});

test("sheetOf turns an account into the C9 sheet: the Baseline vector, byte for byte", () => {
  const cat = catalogue();
  const baseline = JSON.parse(VECTORS.sheets.vanguard_b1.canonicalJson);
  const stats = Buffer.alloc(48);
  for (const [code, points] of Object.entries(baseline.stats as Record<string, number>)) stats[cat.statByCode.get(code)!.index] = points;
  const essences = zeroAccount("Character").essences;
  for (const e of baseline.essences) {
    const essence = cat.essenceById.get(e.id)!;
    essences[e.slot] = { id: essence.number, grade: e.grade, rated: e.grade, colour: ["empty", "red", "orange", "gold", "yellow", "green", "blue", "navy", "violet", "white"].indexOf(e.colour) };
  }
  const kills = Buffer.alloc(64);
  for (const id of baseline.firstKills) {
    const n = cat.monsterById.get(id)!.number;
    kills[n >> 3] |= 1 << (n & 7);
  }
  const name = Buffer.alloc(24);
  Buffer.from(baseline.name).copy(name);
  const asset = Keypair.generate().publicKey;
  const account = decodeCharacter(encodeAccount("Character", {
    ...zeroAccount("Character"), asset, owner: asset, state: 2, race: cat.raceById.get(baseline.race)!.number,
    class: cat.classById.get(baseline.class)!.number, level: baseline.level, xp: baseline.xp, name, stats, essences, first_kills: kills,
    attuned: 0, warded: 1, zone: 0, look: 0,
  }));
  const sheet = sheetOf(account);
  assert.equal(sheet.asset, asset.toBase58());
  const asBaseline = { ...sheet, asset: "vanguard_b1" };
  assert.equal(canonicalJson(asBaseline), VECTORS.sheets.vanguard_b1.canonicalJson);
  assert.equal(sheetHash(asBaseline).toString("hex"), VECTORS.sheets.vanguard_b1.sheetHash);
});

test("roll, reveal, class and train over HTTP: each view matches the account", async () => {
  const w = world();
  const owner = funded(w.fake);
  const wallet = owner.publicKey.toBase58();
  await withServer(async (call) => {
    const empty = (await call("GET", `/api/wallets/${wallet}`)).body as Record<string, unknown>;
    assert.deepEqual({ wallet: empty.wallet, living: empty.living, characters: empty.characters, deaths: empty.deaths }, { wallet, living: null, characters: [], deaths: 0 });
    assert.deepEqual([empty.items, empty.owed, (empty.purse as { lamports: string; mints: number }).lamports, (empty.purse as { mints: number }).mints], [[], [], "0", 0], "C5 M3: items, owed and the purse");

    const roll = await call("POST", "/api/characters/roll", { wallet });
    assert.equal(roll.status, 200);
    assert.equal(roll.body.asset, assetAddress(w.fake.programId, owner.publicKey, 0).toBase58());
    await signAndSend(w.fake, roll.body.transaction, owner);
    const asset: string = roll.body.asset;
    const living = (await call("GET", `/api/wallets/${wallet}`)).body as Record<string, unknown>;
    assert.deepEqual({ wallet: living.wallet, living: living.living, characters: living.characters, deaths: living.deaths }, { wallet, living: asset, characters: [asset], deaths: 0 });
    assert.equal((await call("POST", "/api/characters/roll", { wallet })).status, 409, "one living character per wallet");

    let view = (await call("GET", `/api/characters/${asset}`)).body;
    assert.equal(view.state, "rolled");
    assert.equal(view.owner, wallet);
    assert.equal(view.index, 0);
    assert.equal(view.race, null);
    assert.equal(view.sheet, null);
    assert.equal(view.roll.commitSlot, w.fake.slot - 1);

    // Too early: the slot the deal needs is not there yet.
    assert.deepEqual((await call("POST", `/api/characters/${asset}/reveal`)).body, { state: "rolled", tx: null });
    w.fake.advanceSlots(3);
    const reveal = await call("POST", `/api/characters/${asset}/reveal`);
    assert.equal(reveal.status, 202);
    assert.equal(reveal.body.state, "dealt");
    assert.equal(typeof reveal.body.tx, "string");
    assert.deepEqual((await call("POST", `/api/characters/${asset}/reveal`)).body, { state: "dealt", tx: null });
    view = (await call("GET", `/api/characters/${asset}`)).body;
    assert.equal(view.state, "dealt");
    assert.ok(catalogue().raceById.has(view.race));
    assert.ok(["fire", "cold", "lightning", "earth", "poison", "holy", "dark"].includes(view.attuned));
    assert.ok(["north", "east", "south", "west"].includes(view.zone));
    assert.equal(view.roll.hashSlot, view.roll.commitSlot + 2);
    assert.match(view.roll.creationSeed, /^[0-9a-f]{64}$/);
    assert.equal(Object.keys(view.stats).length, 37, "every sub-stat, zeros too");
    assert.equal(view.stats.STR >= 10, true, "the every-race floor");

    assert.equal((await call("POST", `/api/characters/${asset}/class`, { class: "bard", name: "Brannoc", look: 2 })).status, 400, "not a class of classes.json");
    assert.equal((await call("POST", `/api/characters/${asset}/class`, { class: "vanguard", name: "", look: 2 })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/class`, { class: "vanguard", name: "x".repeat(25), look: 2 })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/class`, { class: "vanguard", name: "Bran\nnoc", look: 2 })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/class`, { class: "vanguard", name: "Brannoc", look: 4 })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: { BON: 1 } })).status, 409, "a dealt character does not train");
    const chosen = await call("POST", `/api/characters/${asset}/class`, { class: "vanguard", name: "Brannoc", look: 2 });
    assert.equal(chosen.status, 200);
    await signAndSend(w.fake, chosen.body.transaction, owner);
    assert.equal((await call("POST", `/api/characters/${asset}/class`, { class: "striker", name: "Again", look: 0 })).status, 409, "once, for life");

    view = (await call("GET", `/api/characters/${asset}`)).body;
    assert.equal(view.state, "alive");
    assert.equal(view.class, "vanguard");
    assert.equal(view.name, "Brannoc");
    assert.equal(view.look, 2);
    assert.equal(view.sheet.asset, asset);
    assert.equal(view.sheet.class, "vanguard");
    assert.deepEqual(view.sheet.items[0], { id: "axe_shield", count: 1 });
    assert.equal(view.sheetHash, sheetHash(view.sheet).toString("hex"));

    // Training: nothing unspent at level 1; at level 2 thirty bp.
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: { BON: 1 } })).status, 409, "no bp at level 1");
    levelTwo(w.fake, asset);
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: { NOPE: 1 } })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: { BON: 0 } })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: { BON: 1.5 } })).status, 400);
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: [] })).status, 400);
    const before = (await call("GET", `/api/characters/${asset}`)).body;
    // A legal roll can leave BON close to its race ceiling. Choose enough headroom to test BP.
    const race = catalogue().raceById.get(before.race)!;
    const stat = catalogue().stats.find(({ code, bp }) => bp === 10 && before.stats[code] + 4 <= (race.ceilings[code] ?? 255))!.code;
    assert.equal((await call("POST", `/api/characters/${asset}/train`, { spend: { [stat]: 4 } })).status, 409, "40 bp of 30");
    const train = await call("POST", `/api/characters/${asset}/train`, { spend: { [stat]: 3 } });
    assert.equal(train.status, 200);
    await signAndSend(w.fake, train.body.transaction, owner);
    view = (await call("GET", `/api/characters/${asset}`)).body;
    assert.equal(view.stats[stat], before.stats[stat] + 3);
    assert.equal(view.trainingUnspent, 0);
    assert.equal(view.trainingSpent, 30);
    assert.equal(view.sheet.stats[stat], view.stats[stat]);
    assert.deepEqual(view.essences, [
      { slot: 0, id: "goblin", colour: "green", grade: 9, rated: 9 },
      { slot: 1, id: "razorhound", colour: "red", grade: 9, rated: 9 },
    ]);
    assert.deepEqual(view.firstKills, ["goblin", "goblin_slinger", "razorhound"]);

    assert.equal((await call("GET", `/api/characters/${Keypair.generate().publicKey.toBase58()}`)).status, 404);
    assert.equal((await call("GET", "/api/characters/not-an-address")).status, 400);
    assert.equal((await call("GET", "/api/wallets/nope")).status, 400);
  });
});

test("a ceiling the race sets refuses the training, and the program agrees", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner);
  levelTwo(w.fake, asset);
  const account = (await w.svc.account(new PublicKey(asset)))!;
  const race = catalogue().races.get(account.race)!;
  const [code, ceiling] = Object.entries(race.ceilings)[0];
  const index = catalogue().statByCode.get(code)!.index;
  const stats = Buffer.from(account.stats);
  stats[index] = ceiling;
  patch(w.fake, asset, { stats });
  await assert.rejects(w.svc.trainTransaction(asset, { spend: { [code]: 1 } }), (err: ChainRefusal) => err.status === 409 && /ceiling/.test(err.message));
});

test("the sweep reveals every roll, and re-commits one whose window has passed", async () => {
  const w = world();
  const a = funded(w.fake);
  const b = funded(w.fake);
  const first = await character(w, a, "rolled");
  w.fake.advanceSlots(600); // the first roll's slot has left SlotHashes
  const second = await character(w, b, "rolled");
  let swept = await w.svc.sweep();
  assert.deepEqual(swept.recommitted, [first]);
  assert.deepEqual(swept.waiting, [second]);
  w.fake.advanceSlots(3);
  swept = await w.svc.sweep();
  assert.deepEqual(swept.revealed.sort(), [first, second].sort());
  assert.equal((await w.svc.view(first)).roll.recommits, 1);
  assert.equal((await w.svc.view(second)).state, "dealt");
  assert.deepEqual(await w.svc.sweep(), { revealed: [], recommitted: [], waiting: [] });
});

test("a reveal call shares the transaction already started by the sweep", async (t) => {
  const w = world();
  const asset = await character(w, funded(w.fake), "rolled");
  w.fake.advanceSlots(3);
  const send = w.fake.send.bind(w.fake);
  const started = Promise.withResolvers<void>();
  const release = Promise.withResolvers<void>();
  const submitted = t.mock.method(w.fake, "send", async (...args: Parameters<typeof w.fake.send>) => {
    started.resolve();
    await release.promise;
    return send(...args);
  });

  const sweep = w.svc.sweep();
  await started.promise;
  const reveal = w.svc.reveal(asset);
  await new Promise<void>((resolve) => setImmediate(resolve));
  release.resolve();
  const [swept, result] = await Promise.all([sweep, reveal]);

  assert.equal(submitted.mock.callCount(), 1);
  assert.deepEqual(swept, { revealed: [asset], recommitted: [], waiting: [] });
  assert.equal(result.state, "dealt");
  assert.equal(typeof result.tx, "string");
});

test("a reveal asked for after the window re-commits and then deals", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner, "rolled");
  w.fake.advanceSlots(600);
  assert.deepEqual(await w.svc.reveal(asset), { state: "rolled", tx: null });
  assert.equal((await w.svc.view(asset)).roll.recommits, 1);
  w.fake.advanceSlots(3);
  assert.equal((await w.svc.reveal(asset)).state, "dealt");
});

test("metadata JSON and portrait follow the character from its roll to its death", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner, "rolled");
  process.env.NOONFALL_PUBLIC_ORIGIN = "https://noonfall.test/";
  await withServer(async (call) => {
    let meta = await call("GET", `/api/characters/${asset}/metadata.json`);
    assert.equal(meta.headers.get("cache-control"), "max-age=60");
    assert.equal(meta.body.name, "Unrevealed delver");
    assert.equal(meta.body.symbol, "NOONFALL");
    assert.equal(meta.body.image, `https://noonfall.test/api/characters/${asset}/portrait.png`);
    assert.equal(meta.body.external_url, `https://noonfall.test/#character=${asset}`);
    delete process.env.NOONFALL_PUBLIC_ORIGIN;
    assert.deepEqual(meta.body.properties, { category: "image", files: [{ uri: meta.body.image, type: "image/png" }] });
    assert.deepEqual(meta.body.attributes.find((a: any) => a.trait_type === "State"), { trait_type: "State", value: "Unrevealed" });
    const sealed = await call("GET", `/api/characters/${asset}/portrait.png`);
    assert.equal(sealed.status, 200);
    assert.equal(sealed.headers.get("content-type"), "image/png");
    assert.deepEqual([...sealed.bytes.subarray(0, 4)], [0x89, 0x50, 0x4e, 0x47]);

    w.fake.advanceSlots(3);
    await w.svc.reveal(asset);
    const { transaction } = await w.svc.classTransaction(asset, { class: "ranger", name: "Wren", look: 0 });
    await signAndSend(w.fake, transaction, owner);
    levelTwo(w.fake, asset);
    meta = await call("GET", `/api/characters/${asset}/metadata.json`);
    const view = await w.svc.view(asset);
    const raceName = catalogue().raceById.get(view.race)!.name;
    assert.equal(meta.body.name, "Wren");
    assert.equal(meta.body.description, `A ${raceName} Ranger of level 2, soulbound to its wallet.`);
    assert.deepEqual(meta.body.attributes, [
      { trait_type: "Race", value: raceName },
      { trait_type: "Class", value: "Ranger" },
      { trait_type: "Level", value: 2 },
      { trait_type: "State", value: "Alive" },
      { trait_type: "Essences", value: "Goblin (green), Razorhound (red)" },
    ]);
    const portrait = await call("GET", `/api/characters/${asset}/portrait.png`);
    assert.equal(portrait.status, 200);
    assert.deepEqual([...portrait.bytes.subarray(0, 4)], [0x89, 0x50, 0x4e, 0x47]);

    patch(w.fake, asset, { state: 4, death_cause: 4, death_tick: 4512, died_slot: 777n });
    meta = await call("GET", `/api/characters/${asset}/metadata.json`);
    assert.deepEqual(meta.body.attributes.slice(3), [
      { trait_type: "State", value: "Fallen" },
      { trait_type: "Essences", value: "Goblin (green), Razorhound (red)" },
      { trait_type: "Fell to", value: "Razorhound" },
      { trait_type: "Died at tick", value: 4512 },
    ]);
    assert.deepEqual((await w.svc.view(asset)).death, { slot: 777, inputHash: "0".repeat(64), tick: 4512, cause: "razorhound" });
    assert.equal((await call("GET", `/api/characters/${Keypair.generate().publicKey.toBase58()}/metadata.json`)).status, 404);
  });
});

test("sessions: the issued time may be 300 s off the server's clock, and not one second more", () => {
  const kp = Keypair.generate();
  const sessions = new Sessions(() => 1_800_000_000);
  for (const issued of [1_800_000_300, 1_799_999_700]) assert.equal(sessions.open(signIn(kp, issued)).wallet, kp.publicKey.toBase58(), `issued ${issued}`);
  for (const issued of [1_800_000_301, 1_799_999_699]) assert.throws(() => sessions.open(signIn(kp, issued)), /too long ago or in the future/, `issued ${issued}`);
});

test("sessions: the signed sign-in text opens a 12-hour session, once", async () => {
  useChain(undefined); // sessions need no chain
  const kp = Keypair.generate();
  await withServer(async (call) => {
    const body = signIn(kp);
    const opened = await call("POST", "/api/session", body);
    assert.equal(opened.status, 200);
    assert.match(opened.body.session, /^[0-9a-f]{64}$/);
    const now = Math.floor(Date.now() / 1000);
    assert.ok(Math.abs(opened.body.expires - (now + 12 * 3600)) <= 2);
    const req = { headers: { authorization: `Bearer ${opened.body.session}` } } as never;
    assert.equal(sessionWallet(req), kp.publicKey.toBase58());
    assert.equal(sessionWallet({ headers: {} } as never), undefined);
    assert.equal(sessionWallet({ headers: { authorization: `Bearer ${"0".repeat(64)}` } } as never), undefined);

    assert.equal((await call("POST", "/api/session", body)).status, 401, "a nonce is used once");
    // Ten seconds past the 300 s window either way, so the server's clock moving on a second
    // between `now` and the call cannot bring the text back inside it.
    assert.equal((await call("POST", "/api/session", signIn(kp, now - 310))).status, 401, "issued too long ago");
    assert.equal((await call("POST", "/api/session", signIn(kp, now + 310))).status, 401, "issued in the future");
    const other = signIn(Keypair.generate());
    assert.equal((await call("POST", "/api/session", { ...other, wallet: kp.publicKey.toBase58() })).status, 401, "the text names another wallet");
    const forged = signIn(kp);
    assert.equal((await call("POST", "/api/session", { ...forged, signature: other.signature })).status, 401, "a signature by another key");
    assert.equal((await call("POST", "/api/session", { ...forged, message: forged.message + "\n" })).status, 401, "exactly the text");
    assert.equal((await call("POST", "/api/session", {})).status, 401);
  });
});

test("without a chain, the character routes and hooks refuse with 503", async () => {
  useChain(undefined);
  await withServer(async (call) => {
    const reply = await call("GET", `/api/characters/${Keypair.generate().publicKey.toBase58()}`);
    assert.equal(reply.status, 503);
    assert.match(reply.body.error, /unavailable/);
  });
  await assert.rejects(beginDescent({ runId: runId(), rift: 2, characters: ["vanguard_b1"] }), (err: ChainRefusal) => err.status === 503 && /unavailable/.test(err.message));
  assert.throws(() => chain(), /unavailable/);
});

test("checkCharacter: the owner's living character, in band, or a refusal with its status", async () => {
  const w = world();
  const owner = funded(w.fake);
  const stranger = funded(w.fake);
  const wallet = owner.publicKey.toBase58();
  const rolled = await character(w, owner, "rolled");
  const status = (p: Promise<unknown>) => p.then(() => 200, (err: ChainRefusal) => err.status);
  assert.equal(await status(checkCharacter(wallet, rolled)), 409, "rolled is not playable");
  w.fake.advanceSlots(3);
  await w.svc.reveal(rolled);
  assert.equal(await status(checkCharacter(wallet, rolled)), 409, "dealt is not playable");
  const { transaction } = await w.svc.classTransaction(rolled, { class: "striker", name: "Ash", look: 3 });
  await signAndSend(w.fake, transaction, owner);
  const view = await checkCharacter(wallet, rolled);
  assert.equal(view.state, "alive");
  assert.equal(view.sheet.class, "striker");
  assert.equal(await status(checkCharacter(stranger.publicKey.toBase58(), rolled)), 403);
  assert.equal(await status(checkCharacter(wallet, Keypair.generate().publicKey.toBase58())), 404);
  assert.equal(await status(checkCharacter(wallet, rolled, 1)), 409, "level 1 is below band I");
  levelTwo(w.fake, rolled);
  assert.equal(await status(checkCharacter(wallet, rolled, 1)), 200);
  assert.equal(await status(checkCharacter(wallet, rolled, 2)), 409, "level 2 is below band II");
  const account = (await w.svc.account(new PublicKey(rolled)))!;
  const essences = account.essences.map((e) => ({ ...e }));
  essences[1] = { id: 5, grade: 8, rated: 6, colour: 13 }; // Hoarfang rates 6: above band I's best grade 7
  patch(w.fake, rolled, { essences });
  assert.equal(await status(checkCharacter(wallet, rolled, 1)), 409);
  patch(w.fake, rolled, { state: 3 });
  assert.equal(await status(checkCharacter(wallet, rolled)), 409, "in a descent");
  patch(w.fake, rolled, { state: 4 });
  assert.equal(await status(checkCharacter(wallet, rolled)), 409, "fallen");
});

async function party(w: ReturnType<typeof world>, size: number) {
  const owners = Array.from({ length: size }, () => funded(w.fake));
  const assets: string[] = [];
  for (const [i, owner] of owners.entries()) assets.push(await character(w, owner, "alive", ["vanguard", "striker", "ranger"][i % 3], `Delver ${i}`));
  return { owners, assets };
}

test("beginDescent locks the whole party in one transaction and returns the sheets after the lock", async () => {
  const w = world();
  const { assets } = await party(w, 3);
  const id = runId(7);
  const sent = w.fake.history.length;
  const sheets = await beginDescent({ runId: id, rift: 2, practice: false, characters: assets });
  assert.equal(w.fake.history.length, sent + 1, "one transaction");
  assert.deepEqual(w.fake.history.at(-1)!.instructions, ["begin_descent", "begin_descent", "begin_descent"]);
  assert.deepEqual(sheets.map((s) => s.asset), assets);
  for (const asset of assets) assert.deepEqual((await w.svc.view(asset)).descent, { id, since: w.fake.clock });
  // A retry of the same lock sends nothing and returns the same sheets.
  assert.deepEqual(await beginDescent({ runId: id, rift: 2, practice: false, characters: assets }), sheets);
  assert.equal(w.fake.history.length, sent + 1);
  // Another run cannot take a locked character, and nothing of its party is locked.
  const { assets: others } = await party(w, 1);
  await assert.rejects(beginDescent({ runId: runId(8), rift: 2, characters: [others[0], assets[0]] }), (err: ChainRefusal) => err.status === 409 && /slot 1/.test(err.message));
  assert.equal((await w.svc.view(others[0])).state, "alive");
  // Practice reads the sheets and locks nothing.
  const practice = await beginDescent({ runId: runId(9), rift: 2, practice: true, characters: others });
  assert.equal(practice[0].asset, others[0]);
  assert.equal((await w.svc.view(others[0])).state, "alive");
});

test("beginDescent is all or nothing when the program refuses one member", async () => {
  const w = world();
  const { assets } = await party(w, 2);
  // The program, not the server's pre-check, refuses: the character turns dead between the read and the send.
  w.fake.failNext = undefined;
  const original = w.fake.send.bind(w.fake);
  w.fake.send = async (ixs, opts) => {
    patch(w.fake, assets[1], { state: 4 });
    w.fake.send = original;
    return original(ixs, opts);
  };
  await assert.rejects(beginDescent({ runId: runId(3), rift: 2, characters: assets }), (err: ChainRefusal) => err.status === 409 && /NotAlive/.test(err.message));
  assert.equal((await w.svc.view(assets[0])).state, "alive", "slot 0 was not left locked");
});

function verified(id: string, players: string[], owners: Keypair[], delvers: unknown[], over: Record<string, unknown> = {}) {
  return {
    runId: id, room: "ABCD", ranks: true, practice: false, rift: 2,
    players: players.map((character, slot) => ({ slot, name: `p${slot}`, character, wallet: owners[slot].publicKey.toBase58() })),
    sheets: [], outcome: "timeout", ticks: 18_000, clearTick: 0, deaths: 0,
    inputHash: "ab".repeat(32), stateHash: "cd".repeat(32), seed: "07".repeat(32), delvers, items: [], ...over,
  };
}

test("onRunVerified writes every delver's result, a death for ever, and a retry changes nothing", async () => {
  const w = world();
  const { owners, assets } = await party(w, 3);
  const id = runId(11);
  await beginDescent({ runId: id, rift: 2, characters: assets });
  const delvers = [
    { slot: 0, asset: assets[0], xpGained: 3, xp: 3, level: 2, firstKills: ["goblin", "goblin_slinger", "razorhound"], essences: [{ slot: 0, id: "goblin", colour: "green", grade: 9 }], alive: true, death: null },
    { slot: 1, asset: assets[1], xpGained: 1, xp: 1, level: 1, firstKills: ["goblin"], essences: [], alive: false, death: { tick: 4512, cause: "razorhound" } },
    { slot: 2, asset: assets[2], xpGained: 0, xp: 0, level: 1, firstKills: [], essences: [], alive: false, death: { tick: 900, cause: "hypothermia" } },
  ];
  const signatures = await onRunVerified(verified(id, assets, owners, delvers));
  assert.ok(signatures.length >= 1);
  const [a, b, c] = await Promise.all(assets.map((asset) => w.svc.view(asset)));
  assert.equal(a.state, "alive");
  assert.deepEqual([a.level, a.xp, a.trainingUnspent, a.descents, a.deepestFloor, a.bellsEntered], [2, 3, 30, 1, 1, 1]);
  assert.deepEqual(a.firstKills, ["goblin", "goblin_slinger", "razorhound"]);
  assert.deepEqual(a.essences, [{ slot: 0, id: "goblin", colour: "green", grade: 9, rated: 9 }]);
  assert.equal(a.descent, null);
  assert.equal(b.state, "dead");
  assert.deepEqual({ ...b.death, slot: 0 }, { slot: 0, inputHash: "ab".repeat(32), tick: 4512, cause: "razorhound" });
  assert.equal(b.level, 1, "everything gained before a death is written with it");
  assert.deepEqual(b.firstKills, ["goblin"]);
  assert.equal(c.death.cause, "unknown", "a hazard without a number is written as 0");
  assert.ok(w.logs.some((l) => /hypothermia/.test(l)));
  assert.deepEqual(await w.svc.walletView(owners[1].publicKey.toBase58()), { wallet: owners[1].publicKey.toBase58(), living: null, characters: [assets[1]], deaths: 1 });

  // The durable queue retries after a crash: nothing is sent, nothing changes.
  const sent = w.fake.history.length;
  assert.deepEqual(await onRunVerified(verified(id, assets, owners, delvers)), []);
  assert.equal(w.fake.history.length, sent);
  // A dead character can roll no more descents, and its wallet may roll again.
  await assert.rejects(beginDescent({ runId: runId(12), rift: 2, characters: [assets[1]] }), (err: ChainRefusal) => err.status === 409);
  const again = await w.svc.rollTransaction(owners[1].publicKey.toBase58());
  assert.equal(again.asset, assetAddress(w.fake.programId, owners[1].publicKey, 1).toBase58());
});

test("onRunVerified never sends what the program would refuse for ever", async () => {
  const w = world();
  const { owners, assets } = await party(w, 2);
  levelTwo(w.fake, assets[0]); // goblin, goblin_slinger and razorhound killed; slots 0 and 1 filled
  const id = runId(21);
  await beginDescent({ runId: id, rift: 1, characters: assets });
  const delvers = [
    // A level the XP table does not give, a first kill already on the account, a taken slot, an unknown essence.
    { slot: 0, asset: assets[0], xpGained: 6, xp: 9, level: 4, firstKills: ["goblin", "yeti"], essences: [{ slot: 1, id: "yeti", colour: "white", grade: 7 }, { slot: 2, id: "hoarfang", colour: "rainbow", grade: 8 }, { slot: 2, id: "nope", colour: "red", grade: 9 }], alive: true, death: null },
    // No result for slot 1 at all.
  ];
  await onRunVerified(verified(id, assets, owners, delvers, { rift: 1, outcome: "clear", clearTick: 4500 }));
  const a = await w.svc.view(assets[0]);
  assert.equal(a.state, "alive");
  assert.deepEqual([a.level, a.xp, a.trainingUnspent], [3, 9, 60], "the XP table decides the level");
  assert.deepEqual(a.firstKills, ["goblin", "goblin_slinger", "razorhound", "yeti"]);
  assert.deepEqual(a.essences.map((e: any) => [e.slot, e.id, e.rated]), [[0, "goblin", 9], [1, "razorhound", 9], [2, "hoarfang", 6]], "a warden essence rates two grades better");
  assert.equal(a.bellsEntered, 1, "the Rimehollow is sealed: no Bell");
  const b = await w.svc.view(assets[1]);
  assert.equal(b.state, "alive", "abandoned: nothing gained, nothing lost");
  assert.equal(b.descents, 0);
  assert.ok(w.logs.some((l) => /already on the account/.test(l)));
  assert.ok(w.logs.some((l) => /cannot go to slot 1/.test(l)));
  assert.ok(w.logs.some((l) => /no result for slot 1/.test(l)));
});

test("onRunVoid abandons only the characters this run holds; practice sends nothing", async () => {
  const w = world();
  const { owners, assets } = await party(w, 3);
  await beginDescent({ runId: runId(31), rift: 2, characters: assets.slice(0, 2) });
  await beginDescent({ runId: runId(32), rift: 2, characters: [assets[2]] });
  const players = assets.map((character, slot) => ({ slot, character, wallet: owners[slot].publicKey.toBase58() }));
  const signatures = await onRunVoid({ runId: runId(31), practice: false, rift: 2, players, reason: "a crash" });
  assert.equal(signatures.length, 1);
  assert.deepEqual(w.fake.history.at(-1)!.instructions, ["abandon_descent", "abandon_descent"]);
  assert.equal((await w.svc.view(assets[0])).state, "alive");
  assert.equal((await w.svc.view(assets[2])).state, "descent", "another run's lock stands");
  assert.deepEqual(await onRunVoid({ runId: runId(31), practice: false, rift: 2, players }), [], "a retry sends nothing");
  assert.deepEqual(await onRunVoid({ runId: runId(32), practice: true, rift: 2, players }), []);
  assert.deepEqual(await onRunVerified(verified(runId(32), assets, owners, [], { practice: true })), []);
  // A relay that failed to lock (beginDescent threw) calls onRunVoid too: nothing to undo.
  assert.deepEqual(await onRunVoid({ runId: runId(99), practice: false, rift: 2, players }), []);
});

test("five records pack into as few transactions as fit the packet", async () => {
  const w = world();
  const { owners, assets } = await party(w, 5);
  const id = runId(41);
  await beginDescent({ runId: id, rift: 2, characters: assets });
  const delvers = assets.map((asset, slot) => ({ slot, asset, xpGained: 3, xp: 3, level: 2, firstKills: ["goblin", "goblin_slinger", "razorhound"], essences: [{ slot: 0, id: "goblin", colour: "green", grade: 9 }], alive: true, death: null }));
  const sent = w.fake.history.length;
  const signatures = await onRunVerified(verified(id, assets, owners, delvers));
  assert.ok(signatures.length < 5, `${signatures.length} transactions for five records`);
  assert.equal(w.fake.history.length - sent, signatures.length);
  for (const asset of assets) assert.equal((await w.svc.view(asset)).level, 2);
});

test("the guest purse funds a devnet guest once", async () => {
  const w = world();
  const guest = Keypair.generate().publicKey.toBase58();
  await withServer(async (call) => {
    const first = await call("POST", "/api/guest/fund", { wallet: guest });
    assert.equal(first.status, 200);
    assert.equal(first.body.funded, true);
    assert.equal(first.body.lamports, 10_000_000);
    assert.equal(await w.fake.balance(new PublicKey(guest)), 10_000_000n);
    const again = await call("POST", "/api/guest/fund", { wallet: guest });
    assert.deepEqual(again.body, first.body, "idempotent per wallet");
    assert.equal(await w.fake.balance(new PublicKey(guest)), 10_000_000n);
    assert.equal((await call("POST", "/api/guest/fund", { wallet: "nope" })).status, 400);
  });
});

test("the routes the sweep and the view read are where the program puts them", async () => {
  const w = world();
  const owner = funded(w.fake);
  const asset = await character(w, owner, "rolled");
  const raw = (await w.fake.getAccount(characterAddress(w.fake.programId, new PublicKey(asset))))!;
  assert.equal(raw.length, CHARACTER_SIZE);
  assert.equal(raw[CHARACTER_STATE_OFFSET], 0);
  assert.ok(await w.fake.getAccount(walletRecordAddress(w.fake.programId, owner.publicKey)));
});

test("T-176 on the fake: 100 descents of one Bell in parties of five, with outages, each recorded exactly once", async () => {
  const w = world();
  const runs: { id: string; owners: Awaited<ReturnType<typeof party>>["owners"]; assets: string[] }[] = [];
  for (let n = 0; n < 20; n++) {
    const { owners, assets } = await party(w, 5);
    const id = runId(500 + n);
    await beginDescent({ runId: id, rift: 2, characters: assets });
    runs.push({ id, owners, assets });
  }
  let outages = 0;
  for (const [n, r] of runs.entries()) {
    const delvers = r.assets.map((asset, slot) => ({ slot, asset, xpGained: 3, xp: 3, level: 2, firstKills: ["goblin"], essences: [], alive: true, death: null }));
    if (n % 3 === 0) {
      w.fake.failNext = new Error("the cluster dropped the transaction");
      await assert.rejects(onRunVerified(verified(r.id, r.assets, r.owners, delvers)));
      outages += 1;
    }
    await onRunVerified(verified(r.id, r.assets, r.owners, delvers));
    await onRunVerified(verified(r.id, r.assets, r.owners, delvers));   // a duplicate delivery changes nothing
  }
  const records = new Map<string, number>();
  for (const h of w.fake.history) {
    if (!h.instructions.includes("record_descent")) continue;
    for (const a of h.accounts ?? []) records.set(a, (records.get(a) ?? 0) + 1);
  }
  for (const r of runs) {
    for (const asset of r.assets) {
      const view = await w.svc.view(asset);
      assert.deepEqual([view.level, view.state], [2, "alive"], asset);
    }
  }
  const characterAccounts = runs.flatMap((r) => r.assets).map((a) => characterAddress(w.fake.programId, new PublicKey(a)).toBase58());
  assert.ok(characterAccounts.every((c) => records.get(c) === 1), "every character's record was written once, outages and duplicates notwithstanding");
  assert.equal(outages, 7);
});
