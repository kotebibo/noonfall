// Milestone 1 played end to end on one machine, against a server running the in-memory chain
// (NOONFALL_CHAIN=fake, server/src/chain/dev.ts). This drives the bot side of the flow over the
// same HTTP routes and relay a player uses: bot wallets, their characters (roll, reveal, class),
// headless bot clients (game/net/bot_client.gd, the reference pilot) in rooms of their own or in
// a room a person hosts, pool stakes, and the chain's clock. The windowed client is driven by
// tools/e2e/walk.gd.
//
//   node tools/e2e/m1-local.mts <command> [--url http://127.0.0.1:8787] [--dir <work dir>]
//
//   characters --wallets b1:striker,b2:ranger     wallets made and funded, characters rolled, revealed, classed
//   join --code ABCD --wallets b1,b2 [--patience 0]      headless bots join a room (and play it)
//   room --rift 2 --wallets a,b,c [--pool <id>] [--patience 0]   a room of bots: a creates it, all play
//   stake --pool <id> --code ABCD --wallets b1,b2  stakes for a room's party (enter for the first)
//   pool [--party-size 3] [--closes-in 900]        create_pool for the Rimehollow, band I
//   clock --advance <s>                            the chain's clock moves on; settlement runs
//   show [--wallets a,b]                           the characters' views
//
// Against a real local validator (the server run with NOONFALL_RPC_URL), pass --rpc <url> and
// --authority <keypair file> (the Config authority, the server's too) and set NOONFALL_POOL_SECRET
// the same as the server's, so the pool seeds agree:
//   init                                           the program's Config, naming the authority
//   pool [--party-size 3] [--closes-in 900]        create_pool through the chain lane's PoolService
//   settle --pool <id> [--force]                   pay_out and close_pool once entries have closed
//
// Wallet files live in <dir>/wallets/<name>.json (never in the repository). Local play only.

import { spawn } from "node:child_process";
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";
import { loadOrCreate, signTransaction } from "../../server/src/chain/dev_wallet.ts";
import { Web3Adapter, clusterOf } from "../../server/src/chain/adapter.ts";
import { CharacterService } from "../../server/src/chain/characters.ts";
import { idlProgramId, readKeypair } from "../../server/src/chain/env.ts";
import { initializeIx } from "../../server/src/chain/instructions.ts";
import { configAddress } from "../../server/src/chain/layout.ts";
import { PoolService } from "../../server/src/chain/pools.ts";
import { readFileSync } from "node:fs";

const ROOT = resolve(import.meta.dirname, "../..");
const { positionals, values } = parseArgs({
  allowPositionals: true,
  options: {
    url: { type: "string", default: "http://127.0.0.1:8787" },
    dir: { type: "string", default: join(ROOT, ".data", "e2e") },
    wallets: { type: "string", default: "" },
    code: { type: "string", default: "" },
    rift: { type: "string", default: "2" },
    pool: { type: "string", default: "" },
    patience: { type: "string", default: "0" },
    "party-size": { type: "string", default: "3" },
    "closes-in": { type: "string", default: "900" },
    entry: { type: "string", default: "50000000" },
    advance: { type: "string", default: "0" },
    rpc: { type: "string", default: "" },
    authority: { type: "string", default: "" },
    force: { type: "boolean", default: false },
  },
});
const URL_ = values.url!.replace(/\/$/, "");
const DIR = resolve(values.dir!);
const GODOT = process.env.GODOT_BIN ?? "D:\\dev\\tools\\godot\\Godot_v4.7.2-stable_win64_console.exe";
mkdirSync(join(DIR, "wallets"), { recursive: true });
mkdirSync(join(DIR, "logs"), { recursive: true });

const log = (...a: unknown[]) => console.log(new Date().toISOString().slice(11, 19), ...a);
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function api(method: string, path: string, body?: unknown, session?: string): Promise<{ status: number; data: any }> {
  const res = await fetch(URL_ + path, {
    method,
    headers: { "content-type": "application/json", ...(session ? { authorization: `Bearer ${session}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let data: any = text;
  try {
    data = JSON.parse(text);
  } catch {}
  return { status: res.status, data };
}

/** JSON-RPC to the chain: the local validator's own RPC with --rpc, else the server's in-memory chain. */
async function rpc(method: string, params: unknown[]): Promise<any> {
  const body = { jsonrpc: "2.0", id: 1, method, params };
  const data: any = values.rpc
    ? await (await fetch(values.rpc, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body) })).json()
    : (await api("POST", "/api/dev/rpc", body)).data;
  if (data?.error) throw new Error(`${method}: ${JSON.stringify(data.error)}`);
  return data.result;
}

/** Only localhost: this tool never touches devnet or mainnet. */
function localAdapter(): Web3Adapter {
  if (!values.rpc || clusterOf(values.rpc) !== "localnet") throw new Error("--rpc must be a local validator (127.0.0.1 or localhost)");
  if (!values.authority) throw new Error("--authority <keypair file> is required");
  return new Web3Adapter({ rpcUrl: values.rpc, programId: idlProgramId(), authority: readKeypair(readFileSync(values.authority, "utf8")) });
}

function poolService(): PoolService {
  return new PoolService(new CharacterService(localAdapter()), { stateFile: join(DIR, "pools-script.json") });
}

const walletFile = (name: string) => join(DIR, "wallets", `${name}.json`);
const names = () => values.wallets!.split(",").map((s) => s.trim()).filter(Boolean);

/** Signs the server's transaction with the wallet file and sends it to the local chain. */
async function signAndSend(name: string, base64: string): Promise<string> {
  const signed = signTransaction(loadOrCreate(walletFile(name)), base64);
  // The server's blockhash is read at "confirmed"; a "finalized" preflight would not know it yet.
  const signature = await rpc("sendTransaction", [signed, { encoding: "base64", preflightCommitment: "confirmed" }]);
  // A validator needs a moment; the in-memory chain answers at once. Wait for "confirmed",
  // the commitment the server reads at.
  for (let i = 0; i < 60; i++) {
    const status = (await rpc("getSignatureStatuses", [[signature]])).value[0];
    if (status?.err) throw new Error(`transaction ${signature} failed: ${JSON.stringify(status.err)}`);
    if (status && (!values.rpc || status.confirmationStatus === "confirmed" || status.confirmationStatus === "finalized")) return signature;
    await sleep(500);
  }
  throw new Error(`transaction ${signature} not confirmed in 30 s`);
}

async function must(label: string, p: Promise<{ status: number; data: any }>): Promise<any> {
  const r = await p;
  if (r.status < 200 || r.status >= 300) throw new Error(`${label}: ${r.status} ${JSON.stringify(r.data)}`);
  return r.data;
}

async function makeCharacter(spec: string): Promise<void> {
  const [name, cls = "vanguard"] = spec.split(":");
  const kp = loadOrCreate(walletFile(name));
  const wallet = kp.publicKey.toBase58();
  // The guest purse funds three wallets an hour per address; the faucet tops every wallet up.
  await api("POST", "/api/guest/fund", { wallet });
  await rpc("requestAirdrop", [wallet, 2_000_000_000]);
  for (let i = 0; i < 60 && BigInt((await rpc("getBalance", [wallet, { commitment: "confirmed" }])).value) === 0n; i++) await sleep(500);
  const existing = await must(`${name} wallet`, api("GET", `/api/wallets/${wallet}`));
  let asset: string = existing.living ?? "";
  if (!asset) {
    const roll = await must(`${name} roll`, api("POST", "/api/characters/roll", { wallet }));
    await signAndSend(name, roll.transaction);
    asset = roll.asset;
    await api("POST", `/api/characters/${asset}/reveal`, {});
  }
  let view: any = {};
  for (let i = 0; i < 60; i++) {
    view = await must(`${name} view`, api("GET", `/api/characters/${asset}`));
    if (view.state !== "rolled") break;
    await sleep(500);
  }
  if (view.state === "dealt") {
    const tx = await must(`${name} class`, api("POST", `/api/characters/${asset}/class`, { class: cls, name: `Bot ${name.toUpperCase()}`, look: 0 }));
    await signAndSend(name, tx.transaction);
    view = await must(`${name} view`, api("GET", `/api/characters/${asset}`));
  }
  log(`${name}: ${wallet.slice(0, 6)} ${asset.slice(0, 6)} ${view.state} ${view.race} ${view.class} level ${view.level} xp ${view.xp}`);
}

function bot(name: string, args: string[], tag: string, onJson?: (o: any) => void): Promise<{ code: number; out: string }> {
  const out: string[] = [];
  const argv = ["--headless", "--path", join(ROOT, "game"), "-s", "res://net/bot_client.gd", "--", "--url", URL_, "--wallet", walletFile(name), "--patience", values.patience!, ...args];
  const child = spawn(GODOT, argv, { stdio: ["ignore", "pipe", "pipe"] });
  return new Promise((done) => {
    const onData = (chunk: Buffer) => {
      for (const line of chunk.toString().split(String.fromCharCode(10))) {
        const s = line.trim();
        if (!s.startsWith("{")) continue;
        out.push(s);
        log(`[${tag} ${name}] ${s}`);
        try {
          onJson?.(JSON.parse(s));
        } catch {}
      }
    };
    child.stdout.on("data", onData);
    child.stderr.on("data", onData);
    child.on("close", (code) => done({ code: code ?? 1, out: out.join("\n") }));
  });
}

async function joinBots(code: string, wallets: string[]): Promise<void> {
  // A joiner that inherits the host's role must still wait for the whole party.
  const runs = wallets.map((w) => bot(w, ["--code", code, "--party", values["party-size"]!], code));
  const results = await Promise.all(runs);
  log(`room ${code}: bots done, exits ${results.map((r) => r.code).join(",")}`);
}

async function stake(poolId: string, code: string, wallets: string[]): Promise<void> {
  for (const name of wallets) {
    const wallet = loadOrCreate(walletFile(name)).publicKey.toBase58();
    const living = (await must(`${name} wallet`, api("GET", `/api/wallets/${wallet}`))).living;
    const entry = await must(`${name} stake`, api("POST", `/api/pools/${poolId}/enter`, { room: code, wallet, character: living }));
    const sig = await signAndSend(name, entry.transaction);
    log(`${name}: ${entry.kind} party ${entry.partyId} of pool ${poolId} for room ${code} (${sig.slice(0, 10)})`);
  }
}

async function botRoom(rift: string, wallets: string[], poolId: string): Promise<void> {
  const [host, ...rest] = wallets;
  let code = "";
  const hostRun = bot(host, ["--create", rift, "--party", String(wallets.length)], "host", (o) => {
    if (o.room) code = o.room;
  });
  for (let i = 0; i < 120 && !code; i++) await sleep(250);
  if (!code) throw new Error(`${host} did not open a room`);
  log(`room ${code} opened by ${host} (rift ${rift})`);
  if (poolId) await stake(poolId, code, wallets);
  const [h, ...others] = await Promise.all([hostRun, ...rest.map((w) => bot(w, ["--code", code, "--party", String(wallets.length)], code))]);
  log(`room ${code}: bots done, exits ${[h, ...others].map((r) => r.code).join(",")}`);
}

async function show(): Promise<void> {
  for (const name of names()) {
    const wallet = loadOrCreate(walletFile(name)).publicKey.toBase58();
    const w = await must(`${name} wallet`, api("GET", `/api/wallets/${wallet}`));
    const asset = w.living ?? w.characters?.at(-1);
    if (!asset) {
      log(`${name}: no character`);
      continue;
    }
    const v = await must(`${name} view`, api("GET", `/api/characters/${asset}`));
    log(`${name}: ${v.state} ${v.race} ${v.class} level ${v.level} xp ${v.xp} unspent ${v.trainingUnspent} kills [${v.firstKills}] essences ${v.essences?.length ?? 0} descents ${v.descents}${v.death ? ` death ${JSON.stringify(v.death)}` : ""}`);
  }
}

const command = positionals[0];
try {
  if (command === "characters") for (const spec of names()) await makeCharacter(spec);
  else if (command === "join") await joinBots(values.code!, names());
  else if (command === "room") await botRoom(values.rift!, names(), values.pool!);
  else if (command === "stake") await stake(values.pool!, values.code!, names());
  else if (command === "init") {
    const adapter = localAdapter();
    if (await adapter.getAccount(configAddress(adapter.programId))) log(`Config exists at ${configAddress(adapter.programId).toBase58()}`);
    else log(`initialize: ${await adapter.send([initializeIx(adapter.programId, adapter.authority, adapter.authority)])}`);
    log(`program ${adapter.programId.toBase58()}, authority ${adapter.authority.toBase58()}`);
  } else if (command === "pool" && values.rpc) {
    const adapter = localAdapter();
    const created = await poolService().create({
      rift: 1, band: 1, partySize: Number(values["party-size"]), entryLamports: BigInt(values.entry!),
      closesTs: (await adapter.now()) + Number(values["closes-in"]),
    });
    log(`pool ${created.poolId} opened (${created.signature.slice(0, 10)})`);
    console.log(JSON.stringify(created));
  } else if (command === "settle") {
    log(JSON.stringify(await poolService().settle(values.pool!, { force: values.force })));
  } else if (command === "pool") {
    const created = await must("pool", api("POST", "/api/dev/pools", { rift: 1, band: 1, partySize: Number(values["party-size"]), entryLamports: values.entry, closesIn: Number(values["closes-in"]) }));
    log(`pool ${created.poolId} opened (${created.signature.slice(0, 10)})`);
    console.log(JSON.stringify(created));
  } else if (command === "clock") log(JSON.stringify(await must("clock", api("POST", "/api/dev/clock", { advance: Number(values.advance) }))));
  else if (command === "show") await show();
  else throw new Error(`unknown command ${command}; see the header of tools/e2e/m1-local.mts`);
} catch (err) {
  console.error(`m1-local: ${(err as Error).message}`);
  process.exit(1);
}
