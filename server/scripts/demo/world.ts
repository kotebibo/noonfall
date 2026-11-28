// The world the demo scripts work in (T-021): a chain (the in-memory program, kept in a file
// between runs, or a local validator), and the Noonfall server running in this process on top
// of it, so the bots go through the same routes, relay, re-run and record_descent as a player.
//
//   --fake                   the in-memory program (server/src/chain/fake.ts), kept in <dir>/fake-chain.json
//   --url http://127.0.0.1:8899 --authority <keypair file>
//                            a local validator running the program; the keypair is the authority
//                            its Config names (NOONFALL_AUTHORITY_KEYPAIR works too)
//   --url devnet --yes-devnet  devnet, deferred by the owner: refused without the flag
//
// Nothing here writes a key outside <dir>, which is git-ignored (default server/.data/demo/).

import { randomBytes, createPrivateKey, sign } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { join, resolve } from "node:path";
import { Connection, Keypair, LAMPORTS_PER_SOL, PublicKey, SystemProgram, Transaction } from "@solana/web3.js";
import { config } from "../../src/config.ts";
import { Web3Adapter, base58, clusterOf, type ChainAdapter } from "../../src/chain/adapter.ts";
import type { CharacterService } from "../../src/chain/characters.ts";
import { idlProgramId, readKeypair } from "../../src/chain/env.ts";
import { FakeChain, type FakeState } from "../../src/chain/fake.ts";
import { pools as poolService, useChain } from "../../src/chain/hooks.ts";
import { configAddress, decodeAccount } from "../../src/chain/layout.ts";
import type { PoolService } from "../../src/chain/pools.ts";
import { signInText } from "../../src/chain/sessions.ts";
import { createApp, type App } from "../../src/index.ts";

export const DEFAULT_DIR = resolve(import.meta.dirname, "../../.data/demo");

export interface ChainOptions {
  /** The demo directory: the stock, the wallets, the fake chain, the pool seeds. */
  dir: string;
  fake?: boolean;
  url?: string;
  /** The authority's keypair file (a validator); default NOONFALL_AUTHORITY_KEYPAIR. */
  authority?: string;
  yesDevnet?: boolean;
  log?: (line: string) => void;
}

/** A chain the demo can fund wallets on and send wallet-signed transactions to. */
export interface DemoChain {
  kind: "fake" | "localnet" | "devnet";
  adapter: ChainAdapter;
  /** Set for the in-memory program. */
  fake?: FakeChain;
  /** Gives `to` this many lamports (an airdrop on the fake and a local validator, a transfer from the authority on devnet). */
  fund(to: PublicKey, lamports: bigint): Promise<string>;
  balance(of: PublicKey): Promise<bigint>;
  /** Sends a transaction a wallet signed and waits until it is confirmed. */
  sendSigned(tx: Transaction): Promise<string>;
  /** Moves the fake's clock on (rehearsals on the in-memory program only). */
  warp(seconds: number): void;
  /** Writes the fake's accounts to <dir>/fake-chain.json (nothing for a validator). */
  save(): void;
  close(): void;
}

function fakeStateFile(dir: string): string {
  return join(dir, "fake-chain.json");
}

/** The in-memory program, from <dir>/fake-chain.json when it exists; its slots and clock move like a validator's. */
export function openFake(dir: string, options: { tick?: boolean; tickMs?: number } = {}): DemoChain {
  const file = fakeStateFile(dir);
  const wall = () => Math.floor(Date.now() / 1000);
  const kept = existsSync(file) ? (JSON.parse(readFileSync(file, "utf8")) as FakeState) : undefined;
  const fake = kept ? FakeChain.fromState(kept, { programId: idlProgramId() }) : new FakeChain({ programId: idlProgramId(), now: wall() });
  // A kept chain picks up the time that passed while no script ran; a warp ahead stays ahead.
  fake.clock = Math.max(fake.clock, wall());
  const started = Date.now();
  const base = fake.clock;
  let timer: ReturnType<typeof setInterval> | undefined;
  if (options.tick !== false) {
    timer = setInterval(() => {
      fake.advanceSlots(1);
      fake.clock = Math.max(fake.clock, base + Math.floor((Date.now() - started) / 1000));
    }, options.tickMs ?? 400);
    timer.unref();
  }
  return {
    kind: "fake",
    adapter: fake,
    fake,
    async fund(to, lamports) {
      fake.airdrop(to, lamports);
      return "airdrop";
    },
    balance: (of) => fake.balance(of),
    sendSigned: (tx) => fake.sendRaw(tx.serialize()),
    warp(seconds) {
      fake.advanceClock(seconds);
    },
    save() {
      mkdirSync(dir, { recursive: true });
      writeFileSync(`${file}.tmp`, JSON.stringify(fake.exportState()));
      renameSync(`${file}.tmp`, file);
    },
    close() {
      if (timer) clearInterval(timer);
    },
  };
}

/** A local validator (or devnet with --yes-devnet) running the program, with the authority its Config names. */
export async function openCluster(options: ChainOptions): Promise<DemoChain> {
  const url = options.url === "devnet" ? "https://api.devnet.solana.com" : options.url!;
  const cluster = clusterOf(url);
  if (cluster !== "localnet" && cluster !== "devnet") throw new Error(`${url} is ${cluster}: the demo runs on the in-memory program, a local validator or devnet`);
  if (cluster === "devnet" && !options.yesDevnet) throw new Error("devnet spends devnet SOL and is deferred by the owner: pass --yes-devnet when asked to");
  const keyFile = options.authority ?? process.env.NOONFALL_AUTHORITY_KEYPAIR;
  const programId = process.env.NOONFALL_PROGRAM_ID ? new PublicKey(process.env.NOONFALL_PROGRAM_ID) : idlProgramId();
  const connection = new Connection(url, "confirmed");
  const program = await connection.getAccountInfo(programId, "confirmed");
  if (!program?.executable) throw new Error(`program ${programId.toBase58()} is not deployed on ${url}: deploy it first (server/scripts/deploy.ts)`);
  const configInfo = await connection.getAccountInfo(configAddress(programId), "confirmed");
  if (!configInfo) throw new Error(`the program has no Config on ${url}: run server/scripts/deploy.ts --skip-deploy first`);
  const named = decodeAccount("Config", Buffer.from(configInfo.data)).authority as PublicKey;
  if (!keyFile) throw new Error(`Config names ${named.toBase58()} as the authority: pass its keypair with --authority <file>`);
  const authority = readKeypair(readFileSync(keyFile, "utf8"));
  if (!authority.publicKey.equals(named)) throw new Error(`Config names ${named.toBase58()} as the authority, not ${authority.publicKey.toBase58()}`);
  const adapter = new Web3Adapter({ rpcUrl: url, programId, authority, cluster });
  const confirm = async (signature: string) => {
    const latest = await connection.getLatestBlockhash("confirmed");
    const result = await connection.confirmTransaction({ signature, ...latest }, "confirmed");
    if (result.value.err) throw new Error(`${signature} failed: ${JSON.stringify(result.value.err)}`);
    return signature;
  };
  return {
    kind: cluster,
    adapter,
    async fund(to, lamports) {
      if (cluster === "localnet") return confirm(await connection.requestAirdrop(to, Number(lamports)));
      return adapter.send([SystemProgram.transfer({ fromPubkey: adapter.authority, toPubkey: to, lamports })]);
    },
    balance: (of) => adapter.balance(of),
    async sendSigned(tx) {
      return confirm(await connection.sendRawTransaction(tx.serialize(), { preflightCommitment: "confirmed" }));
    },
    warp() {
      throw new Error("only the in-memory program's clock can be moved; a validator's runs on its own");
    },
    save() {},
    close() {},
  };
}

export async function openChain(options: ChainOptions): Promise<DemoChain> {
  if (options.fake && options.url) throw new Error("pass --fake or --url, not both");
  if (options.fake) return openFake(options.dir);
  if (options.url) return openCluster(options);
  throw new Error("pass --fake (the in-memory program) or --url <a local validator>");
}

// ---------------------------------------------------------------- the server

/** A JSON call to the server, as the browser and the bots make it. */
export class Api {
  readonly base: string;
  constructor(base: string) {
    this.base = base.replace(/\/+$/, "");
  }

  async call(method: string, path: string, body?: unknown, session?: string): Promise<{ status: number; body: any }> {
    const response = await fetch(this.base + path, {
      method,
      headers: { "content-type": "application/json", ...(session ? { authorization: `Bearer ${session}` } : {}) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const text = await response.text();
    let parsed: unknown = text;
    try {
      parsed = JSON.parse(text);
    } catch {
      // not JSON: keep the text
    }
    return { status: response.status, body: parsed };
  }

  /** The body of a 2xx answer; throws with the status and the server's error otherwise. */
  async must(method: string, path: string, body?: unknown, session?: string): Promise<any> {
    const reply = await this.call(method, path, body, session);
    if (reply.status < 200 || reply.status >= 300) throw new Error(`${method} ${path}: ${reply.status} ${JSON.stringify(reply.body)}`);
    return reply.body;
  }

  /** Signs the C5 sign-in text with the keypair and opens a session. */
  async signIn(kp: Keypair): Promise<string> {
    const wallet = kp.publicKey.toBase58();
    const message = signInText(wallet, Math.floor(Date.now() / 1000), randomBytes(16).toString("hex"));
    const key = createPrivateKey({ key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), Buffer.from(kp.secretKey.slice(0, 32))]), format: "der", type: "pkcs8" });
    const opened = await this.must("POST", "/api/session", { wallet, message, signature: base58(sign(null, Buffer.from(message, "utf8"), key)) });
    return opened.session as string;
  }
}

export interface DemoServer {
  api: Api;
  app: App;
  svc: CharacterService;
  pools: PoolService;
  close(): Promise<void>;
}

export interface ServerOptions {
  dir: string;
  /** 0 picks a free port; the parties script serves 8787 so people at the demo can join. */
  port?: number;
  host?: string;
  log?: (line: string) => void;
}

/** The Noonfall server in this process, on the demo's chain: rooms, relay, headless re-run, chain hooks. */
export async function startServer(chain: DemoChain, options: ServerOptions): Promise<DemoServer> {
  const log = options.log ?? (() => {});
  // A descent room needs the attempt-seed secret; the demo makes its own unless one is set.
  if (!config.seedSecret) config.seedSecret = process.env.SEED_SECRET || randomBytes(32).toString("hex");
  const secret = process.env.NOONFALL_POOL_SECRET ? Buffer.from(process.env.NOONFALL_POOL_SECRET, "hex") : undefined;
  const svc = useChain(chain.adapter, { revealWaitMs: 8_000, log, pools: { stateFile: join(options.dir, "pools.json"), secret, log } })!;
  const app = createApp({ dataDir: join(options.dir, "server"), roomsPerMinute: 0 });
  await new Promise<void>((done, fail) => {
    app.server.once("error", fail);
    app.server.listen(options.port ?? 0, options.host ?? "127.0.0.1", () => done());
  });
  const address = app.server.address() as AddressInfo;
  return {
    api: new Api(`http://${address.address === "::" ? "127.0.0.1" : address.address}:${address.port}`),
    app,
    svc,
    pools: poolService(),
    async close() {
      svc.stopCrank();
      poolService().stopSettlement();
      await app.close();
    },
  };
}

// ---------------------------------------------------------------- small shared helpers

export const sol = (lamports: bigint): string => (Number(lamports) / LAMPORTS_PER_SOL).toFixed(4);
export const sleep = (ms: number) => new Promise((done) => setTimeout(done, ms));

/** Signs a transaction the server built with the wallet's key and sends it. */
export async function signAndSend(chain: DemoChain, base64: string, signer: Keypair): Promise<string> {
  const tx = Transaction.from(Buffer.from(base64, "base64"));
  tx.partialSign(signer);
  return chain.sendSigned(tx);
}

export function keypairOf(file: string): Keypair {
  return readKeypair(readFileSync(file, "utf8"));
}

export { Keypair };
