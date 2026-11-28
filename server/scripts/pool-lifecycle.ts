// Runs one pool from creation to an exact-sum close and prints every transaction (T-018).
//
//   node server/scripts/pool-lifecycle.ts --fake                         in memory, the fake chain
//   node server/scripts/pool-lifecycle.ts --url http://127.0.0.1:8899    a local validator with the program
//
// Four parties of three and one party that never fills stake 0.05 SOL each; two parties post a
// verified clear (through the same hooks the verifier calls); after the posting window the
// settlement pays every member, first place in full first, and closes the pool. Then it runs the
// settlement a second time and shows that nobody is paid twice.
//
// Members are fresh wallets whose characters are brought to level 2 by a recorded descent the
// script writes itself (a band I pool admits level 2 to 3). That is a shortcut for a test
// cluster only, so the script refuses devnet: there, the demo stock of T-021 earns its levels
// through verified runs. The devnet run of this lifecycle is deferred by the owner.

import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { parseArgs } from "node:util";
import { randomBytes } from "node:crypto";
import { Connection, Keypair, LAMPORTS_PER_SOL, PublicKey, Transaction, sendAndConfirmTransaction } from "@solana/web3.js";
import { Web3Adapter, clusterOf, type ChainAdapter } from "../src/chain/adapter.ts";
import { idlProgramId, readKeypair } from "../src/chain/env.ts";
import { FakeChain } from "../src/chain/fake.ts";
import { beginDescent, onRunVerified, pools, useChain } from "../src/chain/hooks.ts";
import { initializeIx } from "../src/chain/instructions.ts";
import { configAddress, poolAddress } from "../src/chain/layout.ts";

const { values } = parseArgs({ options: { fake: { type: "boolean", default: false }, url: { type: "string" }, authority: { type: "string" }, closes: { type: "string", default: "60" } } });
if (!values.fake && !values.url) throw new Error("pass --fake or --url <local validator>");
const stateDir = mkdtempSync(join(tmpdir(), "noonfall-pool-"));
const ENTRY = 50_000_000n;

let adapter: ChainAdapter;
let fund: (to: PublicKey, sol: number) => Promise<void>;
let sendSigned: (tx: Transaction) => Promise<string>;
let waitUntil: (unix: number) => Promise<void>;
let fake: FakeChain | undefined;
if (values.fake) {
  fake = new FakeChain();
  adapter = fake;
  fund = async (to, sol) => fake!.airdrop(to, BigInt(sol * LAMPORTS_PER_SOL));
  sendSigned = (tx) => fake!.sendRaw(tx.serialize());
  waitUntil = async (unix) => {
    if (fake!.clock < unix) fake!.clock = unix;
  };
} else {
  const url = values.url!;
  if (clusterOf(url) !== "localnet") throw new Error(`${url} is not a local validator; the devnet lifecycle is deferred by the owner`);
  const connection = new Connection(url, "confirmed");
  const authority = values.authority ? readKeypair(readFileSync(values.authority, "utf8")) : Keypair.generate();
  const programId = idlProgramId();
  adapter = new Web3Adapter({ rpcUrl: url, programId, authority });
  fund = async (to, sol) => {
    const signature = await connection.requestAirdrop(to, sol * LAMPORTS_PER_SOL);
    await connection.confirmTransaction({ signature, ...(await connection.getLatestBlockhash()) }, "confirmed");
  };
  sendSigned = async (tx) => {
    const signature = await connection.sendRawTransaction(tx.serialize());
    await connection.confirmTransaction({ signature, ...(await connection.getLatestBlockhash()) }, "confirmed");
    return signature;
  };
  waitUntil = async (unix) => {
    while ((await adapter.now()) < unix) await new Promise((done) => setTimeout(done, 1_000));
  };
  await fund(authority.publicKey, 20);
  if (!(await connection.getAccountInfo(configAddress(programId)))) {
    await sendAndConfirmTransaction(connection, new Transaction().add(initializeIx(programId, authority.publicKey, authority.publicKey, Keypair.generate().publicKey)), [authority]);
  }
}

const log = (line: string) => console.log(line);
const svc = useChain(adapter, { revealWaitMs: 8_000, log: () => {}, pools: { stateFile: join(stateDir, "pools.json"), secret: randomBytes(32) } })!;

async function signed(base64: string, signer: Keypair): Promise<string> {
  const tx = Transaction.from(Buffer.from(base64, "base64"));
  tx.partialSign(signer);
  return sendSigned(tx);
}

/** A fresh wallet with a level-2 character (a recorded descent the script writes: test clusters only). */
async function member(i: number): Promise<{ owner: Keypair; asset: string }> {
  const owner = Keypair.generate();
  await fund(owner.publicKey, 1);
  const roll = await svc.rollTransaction(owner.publicKey.toBase58());
  await signed(roll.transaction, owner);
  fake?.advanceSlots(3);
  const revealed = await svc.reveal(roll.asset);
  if (revealed.state !== "dealt") throw new Error(`member ${i}: not dealt`);
  await signed((await svc.classTransaction(roll.asset, { class: ["vanguard", "striker", "ranger"][i % 3], name: `Member ${i}`, look: i % 4 })).transaction, owner);
  const runId = randomBytes(8).toString("hex");
  await beginDescent({ runId, rift: 2, characters: [roll.asset] });
  await onRunVerified({
    runId, ranks: true, practice: false, rift: 2, players: [{ slot: 0, character: roll.asset, wallet: owner.publicKey.toBase58() }],
    outcome: "timeout", ticks: 18_000, clearTick: 0, deaths: 0, inputHash: randomBytes(32).toString("hex"), stateHash: randomBytes(32).toString("hex"),
    delvers: [{ slot: 0, asset: roll.asset, xpGained: 3, xp: 3, level: 2, firstKills: ["goblin", "goblin_slinger", "razorhound"], essences: [], alive: true, death: null }],
  });
  return { owner, asset: roll.asset };
}

try {
  const closesTs = (await adapter.now()) + Number(values.closes);
  const created = await pools().create({ rift: 1, band: 1, partySize: 3, entryLamports: ENTRY, closesTs, rakeBps: 1_000, minParties: 4 });
  log(`create_pool   ${created.signature}  pool ${created.poolId}, commitment ${created.seedCommitment.slice(0, 16)}...`);
  const parties: Record<string, { owner: Keypair; asset: string }[]> = {};
  let n = 0;
  for (const [room, size] of [["AAAA", 3], ["BBBB", 3], ["CCCC", 3], ["DDDD", 3], ["EEEE", 1]] as const) {
    parties[room] = [];
    for (let slot = 0; slot < size; slot++) {
      const m = await member(n++);
      const entry = await pools().entryTransaction(created.poolId, { room, wallet: m.owner.publicKey.toBase58(), character: m.asset });
      log(`${entry.kind === "enter" ? "enter_party" : "join_party "}   ${await signed(entry.transaction, m.owner)}  room ${room} party ${entry.partyId} slot ${slot}`);
      parties[room].push(m);
    }
  }
  for (const [room, clearTick, deaths] of [["AAAA", 6_000, 1], ["BBBB", 5_400, 0]] as const) {
    const party = parties[room];
    const runId = randomBytes(8).toString("hex");
    await beginDescent({ runId, rift: 1, poolId: created.poolId, characters: party.map((m) => m.asset) });
    const signatures = await onRunVerified({
      runId, ranks: true, practice: false, poolId: created.poolId, rift: 1,
      players: party.map((m, slot) => ({ slot, character: m.asset, wallet: m.owner.publicKey.toBase58() })),
      outcome: "clear", ticks: clearTick + 900, clearTick, deaths, inputHash: randomBytes(32).toString("hex"), stateHash: randomBytes(32).toString("hex"),
      delvers: party.map((m, slot) => ({ slot, asset: m.asset, xpGained: 0, xp: 3, level: 2, firstKills: [], essences: [], alive: true, death: null })),
    });
    log(`post_clear    ${signatures[0]}  room ${room}: clear tick ${clearTick}, ${deaths} deaths (with the records)`);
  }
  log(`waiting for entries to close and the 600 s posting window...`);
  await waitUntil(closesTs);
  const settled = await pools().settle(created.poolId, { force: !fake });
  if (fake) {
    await waitUntil(closesTs + 600);
    Object.assign(settled, await pools().settle(created.poolId));
  }
  for (const [i, p] of settled.paid.entries()) log(`pay_out       party ${p.partyId} slot ${p.memberIndex}  ${p.lamports} lamports${i === 0 ? "  (first place first)" : ""}`);
  for (const s of settled.signatures) log(`  tx          ${s}`);
  const pool = (await pools().pool(BigInt(created.poolId)))!;
  const total = pool.total_lamports;
  const paid = pool.paid_lamports;
  // The rule's rake, computed here from the pool's own numbers: 10% of the full parties' stakes.
  const rake = (BigInt(pool.full_parties) * BigInt(pool.party_size) * pool.entry_lamports * BigInt(pool.rake_bps)) / 10_000n;
  log(`close_pool    ${settled.state}: stakes ${total}, paid ${paid}, rake ${rake}; paid + rake = stakes: ${paid + rake === total}`);
  const again = await pools().settle(created.poolId);
  log(`settle again  ${again.state}, ${again.paid.length} payouts, ${again.signatures.length} transactions: nobody is paid twice`);
  log(`pool account  ${poolAddress(adapter.programId, BigInt(created.poolId)).toBase58()}`);
  process.exitCode = settled.state === "closed" && again.paid.length === 0 ? 0 : 1;
} finally {
  rmSync(stateDir, { recursive: true, force: true });
}
