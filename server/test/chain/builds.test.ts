// The server against each build of the program (ProgramFeatures, layout.ts), each on the fake
// chain running that build: PR #26's; chain/m1-program-finish's (the committed IDL), with the
// class gate of CR-003 and the treasury, pool sim version, rising ids and way out of CR-006
// (T-022); and its core-asset build, with the Core asset accounts of CR-008 (T-036) and the item
// accounts of CR-009 (T-037). Accounts an older build wrote still decode.

import assert from "node:assert/strict";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterEach, test } from "node:test";
import { Keypair, PublicKey, Transaction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { ChainRefusal, encodeName } from "../../src/chain/characters.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { beginDescent, onRunVerified, pools, useChain } from "../../src/chain/hooks.ts";
import { chooseClassIx, closePoolIx, decodeInstruction, instructionsFor, recordDescentIx, rollCharacterIx, setMaxClassIx } from "../../src/chain/instructions.ts";
import {
  ALL_FEATURES,
  CORE_PROGRAM_ID,
  FIRST_FEATURES,
  IDL_FEATURES,
  WAY_OUT_SECONDS,
  accountDiscriminator,
  configAddress,
  decodeAccount,
  encodeFields,
  featuresOfConfig,
  itemAddress,
  poolAddress,
  purseAddress,
  typesFor,
  walletRecordAddress,
  type ProgramFeatures,
} from "../../src/chain/layout.ts";
import { character, funded, levelTwo, runId, signAndSend, type World } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

const TREASURY: ProgramFeatures = IDL_FEATURES;

function build(features: ProgramFeatures, treasury = Keypair.generate().publicKey): World & { treasury: PublicKey } {
  const fake = new FakeChain({ features, treasury });
  const logs: string[] = [];
  const svc = useChain(fake, { revealWaitMs: 0, log: (m) => logs.push(m), pools: { stateFile: join(mkdtempSync(join(tmpdir(), "noonfall-build-")), "pools.json"), secret: Buffer.from("build test secret") } })!;
  return { fake, svc, logs, treasury };
}

test("the class gate (CR-003): choose_class takes 1 to Config.max_class, which only the authority raises, 3 to 5", async () => {
  const w = build(IDL_FEATURES);
  assert.deepEqual(await w.svc.features(), IDL_FEATURES);
  assert.equal(await w.svc.maxClass(), 3, "initialize opens the three classes of milestone 1");
  const owner = funded(w.fake);
  const asset = await character(w, owner, "dealt");
  await assert.rejects(w.svc.classTransaction(asset, { class: "mender", name: "Mira", look: 0 }), (err: ChainRefusal) => err.status === 400 && /not open yet: the program takes classes 1 to 3/.test(err.message));
  // The program refuses it too, whatever the server says.
  const forced = new Transaction({ feePayer: owner.publicKey, recentBlockhash: await w.fake.recentBlockhash() })
    .add(chooseClassIx(w.fake.programId, owner.publicKey, new PublicKey(asset), 4, encodeName("Mira"), 0));
  await assert.rejects(signAndSend(w.fake, forced.serialize({ requireAllSignatures: false }).toString("base64"), owner), (err) => isProgramError(err, "ClassNotAvailable"));
  assert.deepEqual(forced.instructions[0].keys.map((k) => k.pubkey.toBase58()).slice(2), [configAddress(w.fake.programId).toBase58()], "choose_class names the config");

  await assert.rejects(w.svc.setMaxClass(6), (err: ChainRefusal) => err.status === 400);
  const stranger = funded(w.fake);
  const theirs = new Transaction({ feePayer: stranger.publicKey, recentBlockhash: await w.fake.recentBlockhash() }).add(setMaxClassIx(w.fake.programId, stranger.publicKey, 5));
  await assert.rejects(signAndSend(w.fake, theirs.serialize({ requireAllSignatures: false }).toString("base64"), stranger), (err) => isProgramError(err, "Unauthorized"));
  await assert.rejects(w.fake.send([setMaxClassIx(w.fake.programId, w.fake.authority, 2)]), (err) => isProgramError(err, "InvalidChoice"));
  await w.svc.setMaxClass(5);
  assert.equal(await w.svc.maxClass(), 5, "milestone 2 opens Mender and Caster with no upgrade");
  await signAndSend(w.fake, (await w.svc.classTransaction(asset, { class: "mender", name: "Mira", look: 0 })).transaction, owner);
  assert.equal((await w.svc.view(asset)).class, "mender");
});

test("an account an older build wrote still decodes, and the Config's length tells the build", async () => {
  const w = build(IDL_FEATURES);
  const old = Buffer.concat([accountDiscriminator("Config"), w.fake.authority.toBuffer(), Buffer.from([254])]);
  assert.deepEqual(featuresOfConfig(old), FIRST_FEATURES, "PR #26's Config is 41 bytes");
  assert.deepEqual(decodeAccount("Config", old), { authority: w.fake.authority, bump: 254, treasury: PublicKey.default, last_pool_id: 0n, max_class: 0, version: 0 });
  const treasury = Keypair.generate().publicKey;
  const final = Buffer.concat([old, treasury.toBuffer(), Buffer.from([7, 0, 0, 0, 0, 0, 0, 0]), Buffer.from([3])]);
  assert.deepEqual(featuresOfConfig(final), IDL_FEATURES, "chain/m1-program-finish's is 82: treasury, last_pool_id, max_class");
  assert.deepEqual(featuresOfConfig(final, true), ALL_FEATURES);
  assert.deepEqual(decodeAccount("Config", final), { authority: w.fake.authority, bump: 254, treasury, last_pool_id: 7n, max_class: 3, version: 0 }, "P4: an account without the byte is version 0");
  assert.deepEqual(decodeAccount("Config", (await w.fake.getAccount(configAddress(w.fake.programId)))!).max_class, 3);
  assert.throws(() => decodeAccount("Config", old.subarray(0, 30)), /account data ends/);
});

test("PR #26's build: no gate (every class), no treasury, ids one above the largest pool", async () => {
  const w = build(FIRST_FEATURES);
  assert.deepEqual(await w.svc.features(), FIRST_FEATURES);
  assert.equal(await w.svc.maxClass(), 5);
  await assert.rejects(w.svc.setMaxClass(5), (err: ChainRefusal) => err.status === 409);
  const owner = funded(w.fake);
  const asset = await character(w, owner, "dealt");
  await signAndSend(w.fake, (await w.svc.classTransaction(asset, { class: "mender", name: "Mira", look: 0 })).transaction, owner);
  const { poolId, members } = await fullPool(w);
  assert.equal(poolId, "1");
  w.fake.advanceClock(3_600 + 600);
  const settled = await pools().settle(poolId);
  assert.deepEqual([settled.state, settled.refund], ["closed", true]);
  assert.ok(await pools().pool(1n), "PR #26 keeps a refunded pool's account");
  assert.equal(members.length, 4);
});

/** A full pool of four parties of one, with level-2 members. */
async function fullPool(w: World, over: Record<string, unknown> = {}) {
  const { poolId } = await pools().create({ rift: 1, band: 1, partySize: 1, entryLamports: 50_000_000n, closesTs: w.fake.clock + 3_600, rakeBps: 1_000, minParties: 4, ...over });
  const members: { owner: Keypair; asset: string }[] = [];
  for (const [i, room] of ["AAAA", "BBBB", "CCCC", "DDDD"].entries()) {
    const owner = funded(w.fake);
    const asset = await character(w, owner, "alive", "vanguard", `Member ${i}`);
    levelTwo(w.fake, asset);
    const { transaction } = await pools().entryTransaction(poolId, { room, wallet: owner.publicKey.toBase58(), character: asset });
    await signAndSend(w.fake, transaction, owner);
    members.push({ owner, asset });
  }
  return { poolId, members };
}

test("the treasury build (CR-006): ids from Config.last_pool_id, the sim version on the pool, the rake to the treasury", async () => {
  const w = build(TREASURY);
  assert.deepEqual(await w.svc.features(), TREASURY);
  const { poolId, members } = await fullPool(w);
  assert.equal(poolId, "1");
  const pool = decodeAccount("RiftPool", (await w.fake.getAccount(poolAddress(w.fake.programId, 1n)))!);
  assert.ok(pool.sim_version > 0, "create_pool carries the server's simulation version");
  assert.equal(decodeAccount("Config", (await w.fake.getAccount(configAddress(w.fake.programId)))!).last_pool_id, 1n);
  await assert.rejects(pools().create({ poolId: 1n, rift: 1, band: 1, partySize: 1, entryLamports: 50_000_000n, closesTs: w.fake.clock + 60 }), (err: Error) => /PoolIdUsed/.test(err.message));
  // A clear for one party, then settlement: the rake lands in the treasury, not with the authority.
  const run = runId(7);
  await beginDescent({ runId: run, rift: 1, poolId, characters: [members[0].asset] });
  await onRunVerified({
    runId: run, ranks: true, practice: false, poolId, rift: 1, players: [{ slot: 0, character: members[0].asset, wallet: members[0].owner.publicKey.toBase58() }],
    outcome: "clear", ticks: 6_900, clearTick: 6_000, deaths: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32),
    delvers: [{ slot: 0, asset: members[0].asset, xpGained: 0, xp: 3, level: 2, firstKills: [], essences: [], alive: true, death: null }],
  });
  w.fake.advanceClock(3_600 + 600);
  const authorityBefore = await w.fake.balance(w.fake.authority);
  const settled = await pools().settle(poolId);
  assert.equal(settled.state, "closed");
  assert.equal(await w.fake.balance(w.treasury), 20_000_000n, "10% of four stakes of 0.05 SOL");
  assert.ok((await w.fake.balance(w.fake.authority)) <= authorityBefore, "the authority keeps none of it");
  // close_pool names the Config's treasury, or the program refuses it.
  const pool2 = await fullPool(w);
  assert.equal(pool2.poolId, "2", "the next id is above last_pool_id");
  w.fake.advanceClock(3_600 + 600);
  const p2 = (await pools().pool(2n))!;
  const wrong = closePoolIx(w.fake.programId, w.fake.authority, 2n, Buffer.alloc(32), pools().seedOf(2n), true, Keypair.generate().publicKey, TREASURY);
  await assert.rejects(w.fake.send([wrong]), (err) => isProgramError(err, "WrongTreasury"));
  assert.equal(p2.clears_posted, 0);
  // No clear posted: a refund, and the refunded pool's account is closed at the close.
  const refunded = await pools().settle("2");
  assert.deepEqual([refunded.state, refunded.refund, refunded.paid.length], ["closed", true, 4]);
  assert.equal(await pools().pool(2n), null, "a refunded pool's account is closed (its rent back to the authority)");
  assert.equal((await pools().settle("2")).state, "closed", "settling it again finds it closed, not missing");
  assert.equal((await pools().create({ rift: 1, band: 1, partySize: 1, entryLamports: 50_000_000n, closesTs: w.fake.clock + 60 })).poolId, "3", "a closed pool's id never opens again");
});

test("the way out (CR-006): a week after an unsettled pool's close, any member takes the stake back, and the pool is a refund for good", async () => {
  const w = build(TREASURY);
  const { poolId, members } = await fullPool(w);
  const run = runId(9);
  await beginDescent({ runId: run, rift: 1, poolId, characters: [members[1].asset] });
  await onRunVerified({
    runId: run, ranks: true, practice: false, poolId, rift: 1, players: [{ slot: 0, character: members[1].asset, wallet: members[1].owner.publicKey.toBase58() }],
    outcome: "clear", ticks: 6_000, clearTick: 5_100, deaths: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32),
    delvers: [{ slot: 0, asset: members[1].asset, xpGained: 0, xp: 3, level: 2, firstKills: [], essences: [], alive: true, death: null }],
  });
  const me = members[2];
  w.fake.advanceClock(3_600 + 60);
  await assert.rejects(pools().wayOutTransaction(poolId, me.owner.publicKey.toBase58()), (err: ChainRefusal) => err.status === 409 && /a week after/.test(err.message));
  w.fake.advanceClock(WAY_OUT_SECONDS);
  const before = await w.fake.balance(me.owner.publicKey);
  const { transaction, lamports } = await pools().wayOutTransaction(poolId, me.owner.publicKey.toBase58());
  assert.equal(lamports, "50000000");
  await signAndSend(w.fake, transaction, me.owner);
  assert.equal(await w.fake.balance(me.owner.publicKey), before + 50_000_000n, "the stake back (the fake charges no fee)");
  const pool = (await pools().pool(BigInt(poolId)))!;
  assert.equal(pool.way_out, true);
  await assert.rejects(pools().wayOutTransaction(poolId, me.owner.publicKey.toBase58()), (err: ChainRefusal) => err.status === 409);
  // The server's settlement now refunds everyone else, takes no rake and closes the pool.
  const settled = await pools().settle(poolId);
  assert.deepEqual([settled.state, settled.refund, settled.paid.length], ["closed", true, 3]);
  assert.equal(await w.fake.balance(w.treasury), 0n, "no rake from a refund");
});

test("the core-asset build (CR-008): roll and class name the asset and the Core program", async () => {
  const w = build(ALL_FEATURES);
  const owner = funded(w.fake);
  const asset = await character(w, owner, "alive");
  assert.equal((await w.svc.view(asset)).state, "alive");
  const { ix } = rollCharacterIx(w.fake.programId, owner.publicKey, 1, ALL_FEATURES);
  assert.deepEqual(ix.keys.map((k) => [k.pubkey.toBase58() === CORE_PROGRAM_ID ? "core" : "", k.isWritable]).slice(3, 6), [["", true], ["", true], ["core", false]], "asset writable, then the character, then Core");
  const cls = chooseClassIx(w.fake.programId, owner.publicKey, new PublicKey(asset), 1, encodeName("Brannoc"), 0, ALL_FEATURES);
  assert.deepEqual(cls.keys.map((k) => k.isWritable), [true, true, false, true, false, false], "owner pays the longer name; the asset is renamed");
  assert.equal(cls.keys[3].pubkey.toBase58(), asset);
  // The builds differ only where CR-008 and CR-009 say: everything else is the treasury build's.
  for (const [name, def] of Object.entries(instructionsFor(ALL_FEATURES))) {
    if (!["roll_character", "choose_class", "record_descent", "create_item_collection"].includes(name)) assert.deepEqual(def, instructionsFor(TREASURY)[name], name);
  }
  // record_descent names the holder, its purse, the collection and Core, then each item at its address.
  const record = {
    descent_id: 1n, input_hash: Buffer.alloc(32), xp_gained: 0, level: 2, first_kills: [], essences: [], bell_id: 0, floor: 1, portals: 0, curses: 0, rifts: [],
    death: null, items: [{ id: 9311, asset: null }],
  };
  const rec = recordDescentIx(w.fake.programId, w.fake.authority, new PublicKey(asset), owner.publicKey, record, undefined, ALL_FEATURES, 4);
  assert.equal(rec.keys.length, 11);
  assert.ok(rec.keys[6].pubkey.equals(purseAddress(w.fake.programId, owner.publicKey)) && rec.keys[6].isWritable);
  assert.ok(rec.keys[10].pubkey.equals(itemAddress(w.fake.programId, new PublicKey(asset), 5, 0)) && rec.keys[10].isWritable, "the item at its fifth descent, place 0");
  // A descent with no find still carries the Core accounts.
  const run = runId(3);
  await beginDescent({ runId: run, rift: 2, characters: [asset] });
  await onRunVerified({
    runId: run, ranks: true, practice: false, rift: 2, players: [{ slot: 0, character: asset, wallet: owner.publicKey.toBase58() }],
    outcome: "timeout", ticks: 18_000, clearTick: 0, deaths: 0, inputHash: "ab".repeat(32), stateHash: "cd".repeat(32),
    delvers: [{ slot: 0, asset, xpGained: 3, xp: 3, level: 2, firstKills: ["goblin"], essences: [], alive: true, death: null }],
  });
  assert.equal((await w.svc.view(asset)).level, 2);
  assert.equal(encodeFields(typesFor(ALL_FEATURES).PoolParams, { rift_id: 1, class: 1, band: 1, party_size: 1, entry_lamports: 1n, closes_ts: 1n, rake_bps: 0, min_parties: 4, seed_commitment: Buffer.alloc(32), sim_version: 13 }).length, 2 + 1 + 1 + 1 + 8 + 8 + 2 + 1 + 32 + 2);
});

test("CR-009 forwards the verified Rimehollow relic to its living holder only on a Core build", async () => {
  const cases = [
    { name: "carried out", features: ALL_FEATURES, ranks: true, alive: true, outcome: "clear", holder: 0, carriedIn: null, sends: true },
    { name: "left in remains", features: ALL_FEATURES, ranks: true, alive: true, outcome: "clear", holder: -1, carriedIn: null, sends: false },
    { name: "fallen holder", features: ALL_FEATURES, ranks: true, alive: false, outcome: "clear", holder: 0, carriedIn: null, sends: false },
    { name: "rejected clear", features: ALL_FEATURES, ranks: false, alive: true, outcome: "clear", holder: 0, carriedIn: null, sends: false },
    { name: "wipe", features: ALL_FEATURES, ranks: true, alive: true, outcome: "wipe", holder: 0, carriedIn: null, sends: false },
    { name: "existing asset", features: ALL_FEATURES, ranks: true, alive: true, outcome: "clear", holder: 0, carriedIn: Keypair.generate().publicKey.toBase58(), sends: false },
    { name: "standard build", features: IDL_FEATURES, ranks: true, alive: true, outcome: "clear", holder: 0, carriedIn: null, sends: false },
  ];
  for (const example of cases) {
    const w = build(example.features);
    const owner = funded(w.fake);
    const asset = await character(w, owner);
    const run = runId(4);
    await beginDescent({ runId: run, rift: 1, characters: [asset] });

    const send = w.fake.send.bind(w.fake);
    let checked = false;
    w.fake.send = async (instructions, options) => {
      const ix = instructions[0];
      const decoded = decodeInstruction(ix.data, example.features);
      assert.equal(decoded?.def.name, "record_descent");
      assert.deepEqual(decoded?.args.record.items, example.sends ? [{ id: 9311, asset: null }] : [], example.name);
      checked = true;
      if (!example.sends) return send(instructions, options);
      assert.ok(ix.keys.at(-1)?.pubkey.equals(itemAddress(w.fake.programId, new PublicKey(asset), 1, 0)));
      // Core execution is covered by the programme suite. The fake cannot run the Core CPI.
      return "captured-core-record";
    };
    await onRunVerified({
      runId: run, ranks: example.ranks, practice: false, rift: 1,
      players: [{ slot: 0, character: asset, wallet: owner.publicKey.toBase58() }],
      outcome: example.outcome, ticks: 900, clearTick: 750, deaths: example.alive ? 0 : 1,
      inputHash: "ab".repeat(32), stateHash: "cd".repeat(32),
      delvers: [{ slot: 0, asset, xpGained: 0, firstKills: [], essences: [], alive: example.alive,
        death: example.alive ? null : { tick: 900, cause: "hoarfang" } }],
      items: [{ id: "rimeseal_ring", asset: example.carriedIn, holder: example.holder }],
    });
    assert.equal(checked, true, example.name);
  }
});

test("P4's version bytes: a build with them writes version 1 on every new account; one without reads 0 and keeps its length", async () => {
  const V: ProgramFeatures = { ...TREASURY, versionBytes: true };
  const w = build(V);
  const configBytes = (await w.fake.getAccount(configAddress(w.fake.programId)))!;
  assert.equal(configBytes.length, 83, "the 82-byte Config and its version byte");
  assert.deepEqual([decodeAccount("Config", configBytes).version, featuresOfConfig(configBytes).classGate], [1, true], "the length still tells the build");
  const { poolId, members } = await fullPool(w);
  assert.equal(decodeAccount("RiftPool", (await w.fake.getAccount(poolAddress(w.fake.programId, BigInt(poolId))))!).version, 1);
  const wallet = decodeAccount("WalletRecord", (await w.fake.getAccount(walletRecordAddress(w.fake.programId, members[0].owner.publicKey)))!);
  assert.equal(wallet.version, 1);
  const entries = await w.fake.programAccounts(undefined, [{ offset: 0, bytes: accountDiscriminator("PartyEntry") }]);
  const memberships = await w.fake.programAccounts(undefined, [{ offset: 0, bytes: accountDiscriminator("Membership") }]);
  assert.ok(entries.length > 0 && entries.every((a) => decodeAccount("PartyEntry", a.data).version === 1), "PartyEntry version 1");
  assert.ok(memberships.length > 0 && memberships.every((a) => decodeAccount("Membership", a.data).version === 1), "Membership version 1");
  // An older build's accounts: no byte, version 0, and a rewrite keeps the length.
  const old = build(TREASURY);
  const before = (await old.fake.getAccount(configAddress(old.fake.programId)))!;
  assert.deepEqual([before.length, decodeAccount("Config", before).version], [82, 0]);
  const upgraded = FakeChain.fromState({ ...old.fake.exportState(), features: V }, { programId: old.fake.programId });
  await upgraded.send([setMaxClassIx(upgraded.programId, upgraded.authority, 5)]);
  const grown = (await upgraded.getAccount(configAddress(upgraded.programId)))!;
  assert.deepEqual([grown.length, decodeAccount("Config", grown).version, decodeAccount("Config", grown).max_class], [83, 1, 5], "set_max_class reallocs an older Config by one byte and writes 1");
});

test("deploy's --upgrade-authority hands the program to a multisig vault, which never signs here", async () => {
  const { setUpgradeAuthorityArgs } = await import("../../scripts/upgrade-authority.ts");
  const program = Keypair.generate().publicKey.toBase58();
  const vault = Keypair.generate().publicKey.toBase58();
  const args = setUpgradeAuthorityArgs(program, vault, "/keys/deployer.json", "http://127.0.0.1:8899");
  assert.deepEqual(args.slice(0, 5), ["program", "set-upgrade-authority", program, "--new-upgrade-authority", vault]);
  assert.ok(args.includes("--skip-new-upgrade-authority-signer-check"));
  assert.deepEqual(args.slice(args.indexOf("--upgrade-authority"), args.indexOf("--upgrade-authority") + 2), ["--upgrade-authority", "/keys/deployer.json"]);
  assert.throws(() => setUpgradeAuthorityArgs(program, program, "k", "u"));
});
