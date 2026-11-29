// The city's live server for the client's checks and screenshots: net's real server
// (server/src/index.ts, the city of server/src/city/) on the chain's in-memory program
// (server/src/chain/fake.ts), the way milestone 1 was played on one machine. Nothing here edits a
// server file: it builds the app the way `pnpm server` does and installs the fake chain through
// the chain lane's own `useChain`, then makes two wallets with a character each, signs both in,
// and banks shards and goods for them through a verified rift run's settlement (C15 "at the
// verdict"), as a descent would.
//
//   node game/scenes/city/tests/live_server.mts [--port 8787] [--out <file.json>] [--ttl <s>] [--lord-bell]
//
// --lord-bell (the lobby's check, T-014 and T-136) runs the server's clock ahead, by at most six
// hours, so that the next Bell is one Morrowgrim wakes on (lords.json interval and phase) and a
// party post for it can file a writ. Sign-ins keep the real clock (the chain's sessions).
//
// --out receives {base, wallets: {a, b: {key, session}}, characters: {a, b}} once the server
// listens. --ttl stops it after that many seconds (0, the default, runs until stopped), so a
// check that dies never leaves it behind. Local play only: the chain is in memory and the data
// directory is a fresh temporary one.

import { createRequire } from "node:module";
import { createPrivateKey, randomBytes, randomUUID, sign } from "node:crypto";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { parseArgs } from "node:util";

const { values } = parseArgs({
  options: {
    port: { type: "string", default: "8787" },
    out: { type: "string", default: "" },
    ttl: { type: "string", default: "0" },
    "lord-bell": { type: "boolean", default: false },
  },
});

const ROOT = resolve(import.meta.dirname, "../../../..");
const dataDir = mkdtempSync(join(tmpdir(), "noonfall-city-live-"));
// The settings the server reads at import: a fresh data directory and no headless verifier
// workers (no run is played here, so no Godot is started).
process.env.DATA_DIR = dataDir;
process.env.VERIFY_WORKERS = "0";
// The program as the M3 deploy builds it (net T-159, T-161): the temple's deletion, heirs and the
// surrender answer end to end on the fake.
process.env.NOONFALL_M3 = "1";
process.env.PORT = values.port;

const at = (path: string) => pathToFileURL(join(ROOT, path)).href;
const web3 = createRequire(join(ROOT, "server", "package.json"))("@solana/web3.js");
const { Keypair, PublicKey, Transaction } = web3;
const { createApp } = await import(at("server/src/index.ts"));
const { FakeChain } = await import(at("server/src/chain/fake.ts"));
const { useChain } = await import(at("server/src/chain/hooks.ts"));
const { characterAddress, walletRecordAddress, COLOURS } = await import(at("server/src/chain/layout.ts"));
const essenceJson = JSON.parse(readFileSync(join(ROOT, "game", "data", "essences.json"), "utf8")) as Record<string, unknown>;
const essenceTable = ((essenceJson.essences ?? essenceJson) as Record<string, { colours?: string[] }>);
const { signInText } = await import(at("server/src/chain/sessions.ts"));
const { base58 } = await import(at("server/src/chain/adapter.ts"));

// The server's clock: real time, or with --lord-bell a quarter of an hour into the Bell before one
// that wakes Morrowgrim (C15 M4: awake in Bell b when b mod interval = phase).
let shiftMs = 0;
if (values["lord-bell"]) {
  const lordsJson = JSON.parse(readFileSync(join(ROOT, "game", "data", "lords.json"), "utf8")) as Record<string, { interval?: number; phase?: number }>;
  const m = lordsJson.morrowgrim;
  const interval = m.interval ?? 12;
  const phase = m.phase ?? 0;
  const nowBell = Math.floor(Date.now() / 1_800_000);
  let target = nowBell + 2;
  while (((target % interval) + interval) % interval !== phase) target++;
  shiftMs = ((target - 1) * 1800 + 900) * 1000 - Date.now();
}
const wall = () => Date.now() + shiftMs;

const fake = new FakeChain();
const svc = useChain(fake, { revealWaitMs: 0, log: () => {}, pools: { stateFile: join(dataDir, "pools.json"), secret: Buffer.from("city live check") } });
const app = createApp({ dataDir, roomsPerMinute: 0, wall });
await new Promise<void>((listening) => app.server.listen(Number(values.port), "127.0.0.1", listening));
const base = `http://127.0.0.1:${values.port}`;

async function signAndSend(transaction: string, signer: { publicKey: unknown }): Promise<string> {
  const tx = Transaction.from(Buffer.from(transaction, "base64"));
  tx.partialSign(signer);
  return fake.sendRaw(tx.serialize());
}

/** Rolls, reveals and classes a character for the keypair, as the character screens do. */
async function character(owner: { publicKey: { toBase58(): string } }, cls: string, name: string): Promise<string> {
  const { transaction, asset } = await svc.rollTransaction(owner.publicKey.toBase58());
  await signAndSend(transaction, owner);
  fake.advanceSlots(3);
  const revealed = await svc.reveal(asset);
  if (revealed.state !== "dealt") throw new Error(`the reveal did not deal ${asset}`);
  const { transaction: classTx } = await svc.classTransaction(asset, { class: cls, name, look: 1 });
  await signAndSend(classTx, owner);
  return asset;
}

/** A level-2 character with two band-I essences, as after a Lantern Caves descent (the chain tests' levelTwo). */
function levelTwo(asset: string): void {
  const address = characterAddress(fake.programId, new PublicKey(asset));
  const account = fake.read("Character", address)!;
  const essences = account.essences.map((e: Record<string, unknown>) => ({ ...e }));
  // Each essence in a colour essences.json allows (a warden's is rainbow since the warden-form rule).
  const colourOf = (id: string) => COLOURS.indexOf((essenceTable[id]?.colours ?? ["green"])[0]);
  essences[0] = { id: 1, grade: 9, rated: 9, colour: colourOf("goblin") };
  essences[1] = { id: 3, grade: 9, rated: 9, colour: colourOf("razorhound") };
  essences[2] = { id: 5, grade: 8, rated: 8, colour: colourOf("hoarfang") };
  fake.write("Character", address, { ...account, level: 2, xp: 3, essences, descents: 1, deepest_floor: 1 });
}

/** The C5 sign-in, signed with the keypair (ed25519). */
async function signIn(kp: { publicKey: { toBase58(): string }; secretKey: Uint8Array }): Promise<string> {
  const wallet = kp.publicKey.toBase58();
  const message = signInText(wallet, Math.floor(Date.now() / 1000), randomBytes(16).toString("hex"));
  const der = Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), Buffer.from(kp.secretKey.slice(0, 32))]);
  const signature = base58(sign(null, Buffer.from(message, "utf8"), createPrivateKey({ key: der, format: "der", type: "pkcs8" })));
  const res = await fetch(`${base}/api/session`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ wallet, message, signature }) });
  const body = (await res.json()) as { session?: string };
  if (!body.session) throw new Error(`sign-in refused for ${wallet}: ${JSON.stringify(body)}`);
  return body.session;
}

/** A call to the live server, signed in as a session; throws on anything but a 2xx. */
async function api(method: string, path: string, session: string, body?: Record<string, unknown>): Promise<Record<string, unknown>> {
  const res = await fetch(`${base}${path}`, {
    method,
    headers: { "content-type": "application/json", authorization: `Bearer ${session}` },
    body: body === undefined ? undefined : JSON.stringify(method === "POST" ? { request: randomUUID(), ...body } : body),
  });
  const out = (await res.json()) as Record<string, unknown>;
  if (!res.ok) throw new Error(`${method} ${path}: ${res.status} ${JSON.stringify(out)}`);
  return out;
}

const sheet = async (asset: string) => ((await svc.view(asset)) as { sheet: unknown }).sheet;
const run = () => randomBytes(8).toString("hex");
const nowS = Math.floor(wall() / 1000);

// Brannoc (a), the character every screenshot follows; Wynn (b), a market seller with the Tithe in
// grace; Ysolde (c), who dies in a rift with a piece Brannoc carries out of her remains, and whose
// heir (her wallet's next character, Ysolde II) finds her sealed vault at the bank.
const a = Keypair.generate();
const b = Keypair.generate();
const c = Keypair.generate();
for (const kp of [a, b, c]) fake.airdrop(kp.publicKey, 2_000_000_000n);
const assetA = await character(a, "vanguard", "Brannoc");
const assetB = await character(b, "ranger", "Wynn");
const assetC = await character(c, "striker", "Ysolde");
levelTwo(assetA);
const sessionA = await signIn(a);
const sessionB = await signIn(b);
const sessionC = await signIn(c);
const players = (list: [string, { publicKey: { toBase58(): string } }][]) => list.map(([asset, kp], slot) => ({ slot, character: asset, wallet: kp.publicKey.toBase58() }));

// Shards and goods banked by a verified rift run (a rift run pays no board): the settlement the
// verifier hands the city after a verdict (C15).
await app.city.settleRun({
  runId: run(), status: "verified", bell: 0, rift: 2,
  players: players([[assetA, a], [assetB, b], [assetC, c]]),
  sheets: [await sheet(assetA), await sheet(assetB), await sheet(assetC)],
  delvers: [
    { slot: 0, asset: assetA, alive: true, shards: 320_000, goods: [{ id: "torch", count: 1 }, { id: "small_draught", count: 2 }, { id: "ration", count: 3 }] },
    { slot: 1, asset: assetB, alive: true, shards: 6_000, goods: [{ id: "bandage", count: 2 }] },
    { slot: 2, asset: assetC, alive: true, shards: 130_000, goods: [{ id: "ration", count: 2 }] },
  ],
});

// Ysolde banks a grand draught and wears a mail body into her last descent.
await api("POST", `/api/characters/${assetC}/buy`, sessionC, { id: "grand_draught", count: 1, to: "vault" });
const mail = (await api("POST", `/api/characters/${assetC}/buy`, sessionC, { id: "body", pattern: "mail", tier: 1, count: 1, to: "pack" })).ref as string;
const stateC = await api("GET", `/api/characters/${assetC}/city`, sessionC);
await api("PUT", `/api/characters/${assetC}/loadout`, sessionC, { worn: { ...(stateC.worn as object), body: { ref: mail } }, pack: (stateC.pack as { ref?: string }[]).filter((h) => h.ref !== mail), buttons: {} });
const loadC = await app.city.loadoutOf(assetC);
const sheetC = { ...((await sheet(assetC)) as object), items: loadC.items };
const mailIndex = loadC.items.findIndex((i: { id: string; pattern?: string }) => i.id === "body" && i.pattern === "mail");

// The rift where Ysolde falls: Brannoc lives, carrying her mail body out of her remains.
await app.city.settleRun({
  runId: run(), status: "verified", bell: 0, rift: 2,
  players: players([[assetA, a], [assetC, c]]),
  sheets: [await sheet(assetA), sheetC],
  delvers: [
    { slot: 0, asset: assetA, alive: true, shards: 4_000, goods: [{ id: "ration", count: 2 }, { id: "small_draught", count: 2 }, { id: "torch", count: 1 }] },
    { slot: 1, asset: assetC, alive: false, shards: 0, goods: [], death: { tick: 4210, cause: "goblin" } },
  ],
  items: [{ id: "body", pattern: "mail", tier: 1, asset: null, from: 1, index: mailIndex, holder: 0, taken: 1, wear: 236, wearSpent: 64 }],
});
// record_descent writes the death on chain (the in-memory program, as the verifier's record would).
{
  const address = characterAddress(fake.programId, new PublicKey(assetC));
  fake.write("Character", address, { ...fake.read("Character", address)!, state: 4, died_slot: 1n, death_tick: 4210, death_cause: 1 });
  const record = walletRecordAddress(fake.programId, c.publicKey);
  fake.write("WalletRecord", record, { ...fake.read("WalletRecord", record)!, living: PublicKey.default, deaths: 1 });
}
const assetC2 = await character(c, "striker", "Ysolde II");
await api("GET", `/api/characters/${assetC2}/city`, sessionC);

// A party post for the next Bell: Brannoc leads, Wynn joins; the Guild desk sells it the Tether.
const nextBell = ((await (await fetch(`${base}/api/bells/next`)).json()) as { bell: number }).bell;
const room = await api("POST", "/api/rooms", sessionA, { bell: nextBell, character: assetA });
await api("POST", `/api/rooms/${room.code}/join`, sessionB, { character: assetB });

// Wynn: twelve Bells of thin hauls, so its first Tithe falls due unpaid, and one more: grace.
const bellNow = Math.floor(nowS / 1800);
for (let i = 0; i < 13; i++) {
  await app.city.settleRun({
    runId: run(), status: "verified", bell: bellNow - 40 + i, rift: 0,
    players: players([[assetB, b]]), sheets: [await sheet(assetB)],
    delvers: [{ slot: 0, asset: assetB, alive: true, shards: 1_500, goods: [{ id: "bandage", count: 2 }] }],
  });
}

// Ysolde's wallet is past the trade gate (her first roll 30 days ago, 25 Bells entered between its
// characters), so Ysolde II, banking a rift's haul, puts two flares on the listing board.
{
  const address = characterAddress(fake.programId, new PublicKey(assetC));
  fake.write("Character", address, { ...fake.read("Character", address)!, rolled_ts: BigInt(nowS - 30 * 86_400), bells_entered: 25 });
}
await app.city.settleRun({
  runId: run(), status: "verified", bell: 0, rift: 2,
  players: players([[assetC2, c]]), sheets: [await sheet(assetC2)],
  delvers: [{ slot: 0, asset: assetC2, alive: true, shards: 15_000, goods: [{ id: "ration", count: 2 }, { id: "torch", count: 1 }] }],
});
await api("POST", `/api/characters/${assetC2}/buy`, sessionC, { id: "flare", count: 3, to: "vault" });
await api("POST", `/api/characters/${assetC2}/market`, sessionC, { id: "flare", count: 2, price: 260 });

const fixture = {
  base,
  dataDir,
  wallets: { a: { key: a.publicKey.toBase58(), session: sessionA }, b: { key: b.publicKey.toBase58(), session: sessionB }, c: { key: c.publicKey.toBase58(), session: sessionC } },
  characters: { a: assetA, b: assetB, c: assetC, c2: assetC2 },
  room: { code: room.code, token: room.token, slot: room.slot, bell: nextBell },
  shiftS: Math.round(shiftMs / 1000),
};
if (values.out) writeFileSync(values.out, JSON.stringify(fixture, null, 2));
console.log(`city live server on ${base} (fake chain, data in ${dataDir})`);
console.log(JSON.stringify(fixture));

const stop = async () => {
  await app.close().catch(() => {});
  process.exit(0);
};
process.on("SIGINT", () => void stop());
process.on("SIGTERM", () => void stop());
const ttl = Number(values.ttl);
if (ttl > 0) setTimeout(() => void stop(), ttl * 1000).unref();
