// Deploys the noonfall program and creates its Config (the program's `initialize`), on a local
// validator or on devnet. Never mainnet: the script refuses any URL that is not devnet or local.
//
//   node server/scripts/deploy.ts --url http://127.0.0.1:8899
//   node server/scripts/deploy.ts --url devnet --yes-devnet          (deferred by the owner: do not run yet)
//
// Options:
//   --url <rpc>            the cluster: a local validator's URL, or "devnet"
//   --keypair <path>       the deployer, who also becomes the Config authority (default ~/.config/solana/id.json)
//   --authority <base58>   name another key as the authority in Config
//   --treasury <base58>    the key that receives the rake (a build with T-022's treasury, CR-006; it signs nothing)
//   --max-class <n>        then open classes 1 to n (3 to 5) with set_max_class (CR-003); needs the
//                          authority's keypair as --keypair
//   --core-asset           the binary is the core-asset build: create the items collection (CR-009)
//                          once, signed by the authority (--keypair)
//   --program <path>       the built program (default target/deploy/noonfall.so; build with `anchor build`)
//   --program-keypair <p>  the program's address keypair (default target/deploy/noonfall-keypair.json)
//   --usdc-mint-keypair <p> the wallet rail (P7): create the devnet or local USDC test mint at this
//                          keypair's address (made with solana-keygen new; reused if it exists),
//                          6 decimals, mint authority the deployer. The program takes the mint at
//                          build time: run once with --skip-deploy, build with NOONFALL_USDC_MINT,
//                          then deploy; the server runs with NOONFALL_WALLET_RAIL=1 and the same mint
//   --upgrade-authority <base58>  after everything else, hand the program's upgrade authority to
//                          this Squads multisig vault (T-151); the deployer's keypair is the current one
//   --skip-deploy          only create the Config of a program already deployed
//   --yes-devnet           required to touch devnet, so nobody spends devnet SOL by accident
//
// It prints the program id, the Config address and the authority, which is what the server needs:
//   NOONFALL_RPC_URL=<rpc> NOONFALL_PROGRAM_ID=<id> NOONFALL_AUTHORITY_KEYPAIR=<path> pnpm server
//
// Nothing here writes a key anywhere; the keypair files stay where they are, outside git.

import { spawnSync } from "node:child_process";
import { existsSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";
import { Connection, LAMPORTS_PER_SOL, PublicKey, Transaction, sendAndConfirmTransaction } from "@solana/web3.js";
import { clusterOf } from "../src/chain/adapter.ts";
import { readKeypair } from "../src/chain/env.ts";
import { initializeIx, setMaxClassIx } from "../src/chain/instructions.ts";
import { IDL_FEATURES, MAX_CLASS, MIN_MAX_CLASS, configAddress, decodeAccount, featuresOfConfig } from "../src/chain/layout.ts";

import { ensureItemCollection } from "./item-collection.ts";
import { ensureUsdcTestMint } from "./usdc-mint.ts";
import { setUpgradeAuthorityArgs } from "./upgrade-authority.ts";

const ROOT = resolve(import.meta.dirname, "../..");

function fail(message: string): never {
  console.error(`deploy: ${message}`);
  process.exit(1);
}

const { values } = parseArgs({
  options: {
    url: { type: "string" },
    keypair: { type: "string", default: join(homedir(), ".config", "solana", "id.json") },
    authority: { type: "string" },
    treasury: { type: "string" },
    "max-class": { type: "string" },
    "core-asset": { type: "boolean", default: false },
    program: { type: "string", default: join(ROOT, "target", "deploy", "noonfall.so") },
    "program-keypair": { type: "string", default: join(ROOT, "target", "deploy", "noonfall-keypair.json") },
    "skip-deploy": { type: "boolean", default: false },
    "usdc-mint-keypair": { type: "string" },
    "upgrade-authority": { type: "string" },
    "yes-devnet": { type: "boolean", default: false },
  },
});

const url = values.url === "devnet" ? "https://api.devnet.solana.com" : values.url;
if (!url) fail("--url is required (a local validator's URL, or devnet)");
const cluster = clusterOf(url);
if (cluster !== "devnet" && cluster !== "localnet") fail(`${url} is ${cluster}; this script deploys to devnet or a local validator only`);
if (cluster === "devnet" && !values["yes-devnet"]) fail("deploying to devnet spends devnet SOL: pass --yes-devnet when the owner has asked for it");

const deployer = readKeypair(readFileSync(values.keypair!, "utf8"));
const programKeypair = readKeypair(readFileSync(values["program-keypair"]!, "utf8"));
const programId = programKeypair.publicKey;
const idl = JSON.parse(readFileSync(join(ROOT, "target", "idl", "noonfall.json"), "utf8")) as { address: string };
if (idl.address !== programId.toBase58()) fail(`target/idl names ${idl.address} but the program keypair is ${programId.toBase58()}`);
const authority = values.authority ? new PublicKey(values.authority) : deployer.publicKey;
if (IDL_FEATURES.treasury && !values.treasury) fail("this build pays the rake to a treasury (CR-006): pass --treasury <base58>, a key that is not the authority");
const treasury = values.treasury ? new PublicKey(values.treasury) : undefined;
if (treasury && !IDL_FEATURES.treasury) fail("this build has no treasury yet (target/idl/noonfall.json): leave --treasury out");
const connection = new Connection(url, "confirmed");

const balance = await connection.getBalance(deployer.publicKey);
console.log(`cluster   ${cluster} (${url})`);
console.log(`deployer  ${deployer.publicKey.toBase58()}  ${(balance / LAMPORTS_PER_SOL).toFixed(4)} SOL`);
console.log(`program   ${programId.toBase58()}`);

let usdcMint: PublicKey | undefined;
if (values["usdc-mint-keypair"]) {
  const mintKeypair = readKeypair(readFileSync(values["usdc-mint-keypair"], "utf8"));
  const made = await ensureUsdcTestMint(
    deployer.publicKey, mintKeypair,
    (size) => connection.getMinimumBalanceForRentExemption(size),
    async (address) => !!(await connection.getAccountInfo(address, "confirmed")),
    (ixs, signers) => sendAndConfirmTransaction(connection, new Transaction().add(...ixs), [deployer, ...signers], { commitment: "confirmed" }),
  );
  usdcMint = made.mint;
  console.log(`usdc      test mint ${made.mint.toBase58()} ${made.signature ? `created in ${made.signature}` : "exists"}; build and run with NOONFALL_USDC_MINT=${made.mint.toBase58()}`);
}

if (!values["skip-deploy"]) {
  if (!existsSync(values.program!)) fail(`${values.program} does not exist: build it with \`anchor build\` first`);
  const size = statSync(values.program!).size;
  const rent = await connection.getMinimumBalanceForRentExemption(size + 45);
  console.log(`binary    ${size} bytes; program data rent about ${(rent / LAMPORTS_PER_SOL).toFixed(4)} SOL`);
  if (balance < rent + 0.05 * LAMPORTS_PER_SOL) fail("the deployer cannot pay the program's rent");
  const deploy = spawnSync(
    "solana",
    ["program", "deploy", values.program!, "--program-id", values["program-keypair"]!, "--keypair", values.keypair!, "--url", url, "--commitment", "confirmed"],
    { stdio: "inherit", shell: process.platform === "win32" },
  );
  if (deploy.status !== 0) fail("solana program deploy failed");
}

const config = configAddress(programId);
const existing = await connection.getAccountInfo(config, "confirmed");
if (existing) {
  const named = decodeAccount("Config", Buffer.from(existing.data)).authority as PublicKey;
  console.log(`config    ${config.toBase58()} exists; authority ${named.toBase58()}`);
  if (!named.equals(authority)) console.warn("deploy: the Config names another authority than the one asked for; initialize runs once and cannot change it");
} else {
  const tx = new Transaction().add(initializeIx(programId, deployer.publicKey, authority, treasury, IDL_FEATURES));
  const signature = await sendAndConfirmTransaction(connection, tx, [deployer], { commitment: "confirmed" });
  console.log(`config    ${config.toBase58()} created in ${signature}; authority ${authority.toBase58()}${treasury ? `, treasury ${treasury.toBase58()}` : ""}`);
}

const configNow = Buffer.from((await connection.getAccountInfo(config, "confirmed"))!.data);
if (featuresOfConfig(configNow).classGate) console.log(`classes   1 to ${decodeAccount("Config", configNow).max_class} may be chosen`);
if (values["core-asset"]) {
  const result = await ensureItemCollection(
    programId, deployer.publicKey,
    async (address) => !!(await connection.getAccountInfo(address, "confirmed")),
    async (instruction) => sendAndConfirmTransaction(connection, new Transaction().add(instruction), [deployer], { commitment: "confirmed" }),
  );
  if (result.signature) console.log(`items     collection ${result.address.toBase58()} created in ${result.signature}; run the server with NOONFALL_CORE_ASSET=1`);
  else console.log(`items     collection ${result.address.toBase58()} exists`);
}
if (values["max-class"]) {
  const n = Number(values["max-class"]);
  if (!Number.isInteger(n) || n < MIN_MAX_CLASS || n > MAX_CLASS) fail(`--max-class is ${MIN_MAX_CLASS} to ${MAX_CLASS}`);
  if (!featuresOfConfig(configNow).classGate) fail("this program has no class gate (CR-003)");
  if (!(decodeAccount("Config", configNow).authority as PublicKey).equals(deployer.publicKey)) fail("set_max_class is the authority's: pass its keypair as --keypair");
  const signature = await sendAndConfirmTransaction(connection, new Transaction().add(setMaxClassIx(programId, deployer.publicKey, n)), [deployer], { commitment: "confirmed" });
  console.log(`classes   1 to ${n} from now on (set_max_class in ${signature})`);
}

if (values["upgrade-authority"]) {
  const vault = new PublicKey(values["upgrade-authority"]).toBase58();
  const moved = spawnSync("solana", setUpgradeAuthorityArgs(programId.toBase58(), vault, values.keypair!, url), { stdio: "inherit", shell: process.platform === "win32" });
  if (moved.status !== 0) fail("solana program set-upgrade-authority failed");
  console.log(`upgrade   authority now the multisig ${vault}: upgrades go through a Squads proposal`);
}

console.log("\nRun the server against it:");
console.log(`  NOONFALL_RPC_URL=${url} NOONFALL_PROGRAM_ID=${programId.toBase58()} NOONFALL_AUTHORITY_KEYPAIR=<the authority's keypair file>${usdcMint ? ` NOONFALL_WALLET_RAIL=1 NOONFALL_USDC_MINT=${usdcMint.toBase58()}` : ""} pnpm server`);
