// The T-035 end-to-end run against a real cluster: a fresh wallet signs in, rolls, is revealed
// by the server, chooses a class, is locked for a descent, has the descent recorded (as the
// verifier would after a run that earned level 2), and trains; after every step the character
// view the server answers is compared with the account read straight from the cluster.
//
//   solana-test-validator --reset --ledger <dir> --bpf-program <program id> target/deploy/noonfall.so
//   node server/scripts/character-e2e.ts --url http://127.0.0.1:8899
//
// On a local validator it makes its own authority (and the program's Config, if missing) and
// airdrops what it needs. On devnet (deferred by the owner) it needs --authority <keypair file> of
// the key named in Config and --yes-devnet, and a funded --player <keypair file>.
// It stops at the first step the program cannot do yet and says which.

import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { parseArgs } from "node:util";
import { Connection, Keypair, LAMPORTS_PER_SOL, PublicKey, Transaction, sendAndConfirmTransaction } from "@solana/web3.js";
import { Web3Adapter, clusterOf } from "../src/chain/adapter.ts";
import { idlProgramId, readKeypair } from "../src/chain/env.ts";
import { beginDescent, onRunVerified, useChain } from "../src/chain/hooks.ts";
import { initializeIx } from "../src/chain/instructions.ts";
import { characterAddress, configAddress, decodeAccount } from "../src/chain/layout.ts";
import { characterView, decodeCharacter } from "../src/chain/sheet.ts";
import { signInText } from "../src/chain/sessions.ts";
import { base58 } from "../src/chain/adapter.ts";
import { createPrivateKey, randomBytes, sign } from "node:crypto";
import { createApp } from "../src/index.ts";

const { values } = parseArgs({
  options: {
    url: { type: "string", default: "http://127.0.0.1:8899" },
    program: { type: "string" },
    authority: { type: "string" },
    player: { type: "string" },
    "yes-devnet": { type: "boolean", default: false },
  },
});
const url = values.url === "devnet" ? "https://api.devnet.solana.com" : values.url!;
const cluster = clusterOf(url);
if (cluster !== "localnet" && cluster !== "devnet") throw new Error(`${url} is ${cluster}: local validators and devnet only`);
if (cluster === "devnet" && !values["yes-devnet"]) throw new Error("devnet spends devnet SOL: pass --yes-devnet when the owner has asked for it");
const programId = values.program ? new PublicKey(values.program) : idlProgramId();
const connection = new Connection(url, "confirmed");

async function airdrop(to: PublicKey, sol: number): Promise<void> {
  const signature = await connection.requestAirdrop(to, sol * LAMPORTS_PER_SOL);
  const latest = await connection.getLatestBlockhash("confirmed");
  await connection.confirmTransaction({ signature, ...latest }, "confirmed");
}

const authority = values.authority ? readKeypair(readFileSync(values.authority, "utf8")) : Keypair.generate();
const player = values.player ? readKeypair(readFileSync(values.player, "utf8")) : Keypair.generate();
if (cluster === "localnet") {
  await airdrop(authority.publicKey, 10);
  if (!values.player) await airdrop(player.publicKey, 2);
}

const configInfo = await connection.getAccountInfo(configAddress(programId), "confirmed");
if (!configInfo) {
  if (cluster !== "localnet") throw new Error("the program has no Config: run server/scripts/deploy.ts first");
  await sendAndConfirmTransaction(connection, new Transaction().add(initializeIx(programId, authority.publicKey, authority.publicKey, Keypair.generate().publicKey)), [authority], { commitment: "confirmed" });
  console.log(`config    created, authority ${authority.publicKey.toBase58()}`);
} else {
  const named = decodeAccount("Config", Buffer.from(configInfo.data)).authority as PublicKey;
  if (!named.equals(authority.publicKey)) throw new Error(`Config names ${named.toBase58()} as the authority; pass its keypair with --authority`);
}

useChain(new Web3Adapter({ rpcUrl: url, programId, authority, cluster }), { revealWaitMs: 8_000 });
const dataDir = mkdtempSync(join(tmpdir(), "noonfall-e2e-chain-"));
const app = createApp({ dataDir, roomsPerMinute: 0 });
await new Promise<void>((done) => app.server.listen(0, "127.0.0.1", done));
const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;

async function call(method: string, path: string, body?: unknown): Promise<{ status: number; body: any }> {
  const response = await fetch(base + path, { method, headers: { "content-type": "application/json" }, body: body === undefined ? undefined : JSON.stringify(body) });
  return { status: response.status, body: await response.json() };
}

async function signAndSend(base64: string): Promise<string> {
  const tx = Transaction.from(Buffer.from(base64, "base64"));
  tx.partialSign(player);
  const signature = await connection.sendRawTransaction(tx.serialize());
  const latest = await connection.getLatestBlockhash("confirmed");
  const confirmed = await connection.confirmTransaction({ signature, ...latest }, "confirmed");
  if (confirmed.value.err) throw new Error(`${signature} failed: ${JSON.stringify(confirmed.value.err)}`);
  return signature;
}

/** The view the server answers must be the account, decoded, exactly. */
async function check(asset: string, state: string): Promise<any> {
  const view = (await call("GET", `/api/characters/${asset}`)).body;
  const info = await connection.getAccountInfo(characterAddress(programId, new PublicKey(asset)), "confirmed");
  const direct = characterView(decodeCharacter(Buffer.from(info!.data)));
  if (JSON.stringify(view) !== JSON.stringify(direct)) throw new Error("the view differs from the account");
  if (view.state !== state) throw new Error(`expected state ${state}, the account says ${view.state}`);
  console.log(`  view      ${view.state}  level ${view.level}  xp ${view.xp}  race ${view.race}  class ${view.class}  unspent ${view.trainingUnspent} bp`);
  return view;
}

let step = "sign in";
try {
  const wallet = player.publicKey.toBase58();
  console.log(`cluster   ${cluster} ${url}\nprogram   ${programId.toBase58()}\nplayer    ${wallet}`);
  const nonce = randomBytes(16).toString("hex");
  const message = signInText(wallet, Math.floor(Date.now() / 1000), nonce);
  const key = createPrivateKey({ key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), Buffer.from(player.secretKey.slice(0, 32))]), format: "der", type: "pkcs8" });
  const session = await call("POST", "/api/session", { wallet, message, signature: base58(sign(null, Buffer.from(message), key)) });
  if (session.status !== 200) throw new Error(JSON.stringify(session.body));
  console.log(`1 session  ${session.body.session.slice(0, 16)}...`);

  step = "roll";
  const roll = await call("POST", "/api/characters/roll", { wallet });
  if (roll.status !== 200) throw new Error(JSON.stringify(roll.body));
  const asset: string = roll.body.asset;
  console.log(`2 roll     ${await signAndSend(roll.body.transaction)}  asset ${asset}`);
  await check(asset, "rolled");

  step = "reveal";
  const started = Date.now();
  const revealed = await call("POST", `/api/characters/${asset}/reveal`);
  let view = revealed.body;
  while (view.state === "rolled" && Date.now() - started < 10_000) {
    await new Promise((done) => setTimeout(done, 500));
    view = (await call("GET", `/api/characters/${asset}`)).body;
  }
  if (view.state !== "dealt") throw new Error(`not dealt within 10 s: ${JSON.stringify(revealed.body)}`);
  console.log(`3 reveal   ${revealed.body.tx ?? "(by the sweep)"}  in ${Date.now() - started} ms`);
  await check(asset, "dealt");

  step = "choose_class";
  const cls = await call("POST", `/api/characters/${asset}/class`, { class: "vanguard", name: "Brannoc", look: 2 });
  if (cls.status !== 200) throw new Error(JSON.stringify(cls.body));
  console.log(`4 class    ${await signAndSend(cls.body.transaction)}`);
  await check(asset, "alive");

  step = "begin_descent";
  const runId = randomBytes(8).toString("hex");
  const sheets = await beginDescent({ runId, rift: 2, practice: false, characters: [asset] });
  console.log(`5 begin    run ${runId}, sheet hash of ${sheets[0].name}`);
  await check(asset, "descent");

  step = "record_descent";
  const signatures = await onRunVerified({
    runId, ranks: true, practice: false, rift: 2, players: [{ slot: 0, character: asset, wallet }], outcome: "timeout", ticks: 18_000, clearTick: 0, deaths: 0,
    inputHash: randomBytes(32).toString("hex"), stateHash: randomBytes(32).toString("hex"),
    delvers: [{ slot: 0, asset, xpGained: 3, xp: 3, level: 2, firstKills: ["goblin", "goblin_slinger", "razorhound"], essences: [{ slot: 0, id: "goblin", colour: "green", grade: 9 }], alive: true, death: null }],
  });
  console.log(`6 record   ${signatures.join(", ")}`);
  await check(asset, "alive");

  step = "train";
  const train = await call("POST", `/api/characters/${asset}/train`, { spend: { BON: 3 } });
  if (train.status !== 200) throw new Error(JSON.stringify(train.body));
  console.log(`7 train    ${await signAndSend(train.body.transaction)}`);
  await check(asset, "alive");
  console.log("\nEVERY STEP MATCHED THE ACCOUNT");
  process.exitCode = 0;
} catch (err) {
  console.error(`\nSTOPPED at ${step}: ${(err as Error).message}`);
  process.exitCode = 1;
} finally {
  await app.close();
  rmSync(dataDir, { recursive: true, force: true });
}
