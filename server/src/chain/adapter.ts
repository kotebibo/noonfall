// The server's one door to a Solana cluster. Everything in server/src/chain/ talks to the chain
// through this interface, so the routes and hooks run the same against a real cluster
// (Web3Adapter, @solana/web3.js) and against the in-memory program of the tests (fake.ts).

import {
  ComputeBudgetProgram,
  Connection,
  Keypair,
  PublicKey,
  SendTransactionError,
  SYSVAR_CLOCK_PUBKEY,
  Transaction,
  type TransactionInstruction,
} from "@solana/web3.js";
import { ALL_FEATURES, CORE_PROGRAM_ID, errorName, instructionDiscriminator } from "./layout.ts";
import { instructionsFor } from "./instructions.ts";

/** A transaction the cluster refused, with the program's error code when there was one. */
export class ChainTxError extends Error {
  code?: number;
  errorName?: string;
  logs: string[];
  constructor(message: string, code?: number, logs: string[] = []) {
    super(code === undefined ? message : `${errorName(code) ?? `error ${code}`}: ${message}`);
    this.code = code;
    this.errorName = code === undefined ? undefined : errorName(code);
    this.logs = logs;
  }
}

/** True when `err` is the program refusing with the named error. */
export function isProgramError(err: unknown, ...names: string[]): boolean {
  return err instanceof ChainTxError && err.errorName !== undefined && names.includes(err.errorName);
}

export interface ProgramAccount {
  address: PublicKey;
  data: Buffer;
}

export interface Memcmp {
  offset: number;
  bytes: Buffer;
}

/** One transaction that touched an address, as getSignaturesForAddress lists it. */
export interface SignatureInfo {
  signature: string;
  slot: number;
  /** True when the transaction failed (it touched the address and changed nothing). */
  failed: boolean;
}

export interface SignatureQuery {
  /** Only transactions older than this signature. */
  before?: string;
  /** Stop at this signature (it is not listed). */
  until?: string;
  /** At most this many (the RPC's limit is 1,000). */
  limit?: number;
}

export interface SendOptions {
  /** A compute budget for the transaction (the reveal asks for 400,000). */
  computeUnits?: number;
}

export interface ChainAdapter {
  readonly programId: PublicKey;
  /** The server key named in `Config`: it pays for and signs what the server sends. */
  readonly authority: PublicKey;
  /** "devnet", "localnet", "fake", ... for logs and the guest-fund guard. */
  readonly cluster: string;
  /** The USDC mint of the wallet rail (P7): NOONFALL_USDC_MINT on a cluster; absent when unset. */
  readonly usdcMint?: PublicKey;
  getAccount(address: PublicKey): Promise<Buffer | null>;
  coreAsset(address: PublicKey): Promise<{ owner: PublicKey; frozen: boolean } | null> | { owner: PublicKey; frozen: boolean } | null;
  getAccounts(addresses: PublicKey[]): Promise<(Buffer | null)[]>;
  /** The program's accounts whose bytes match every filter, of one size when `dataSize` is given. */
  programAccounts(dataSize: number | undefined, filters: Memcmp[]): Promise<ProgramAccount[]>;
  balance(address: PublicKey): Promise<bigint>;
  /** A blockhash for a transaction someone else signs. */
  recentBlockhash(): Promise<string>;
  /** Signs with the authority (the fee payer), sends, and resolves with the signature once confirmed. */
  send(instructions: TransactionInstruction[], options?: SendOptions): Promise<string>;
  /** Adds the authority's signature to a transaction a wallet pays for (pool entries are co-signed). */
  cosign(tx: Transaction): void;
  /** Sends a transaction a wallet signed and resolves with its signature once confirmed (the guest relay, T-192). */
  sendRaw?(serialized: Buffer | Uint8Array): Promise<string>;
  /** The cluster's clock, unix seconds. */
  now(): Promise<number>;
  /** The transactions that touched `address`, newest first (getSignaturesForAddress). */
  signatures(address: PublicKey, query?: SignatureQuery): Promise<SignatureInfo[]>;
  /** A confirmed transaction's program events (Anchor's "Program data:" lines, base64), its slot and block time; null when not found yet (T-175). */
  transactionEvents(signature: string): Promise<{ slot: number; blockTime: number | null; events: string[] } | null>;
}

/** Reads the program error code out of whatever web3.js threw or a confirmation returned. */
export function programErrorCode(source: unknown): number | undefined {
  if (source && typeof source === "object") {
    const ie = (source as { InstructionError?: [number, unknown] }).InstructionError;
    if (ie && ie[1] && typeof ie[1] === "object" && "Custom" in (ie[1] as object)) return Number((ie[1] as { Custom: number }).Custom);
  }
  const text = source instanceof Error ? source.message : typeof source === "string" ? source : JSON.stringify(source ?? "");
  const hex = /custom program error: 0x([0-9a-f]+)/i.exec(text);
  if (hex) return parseInt(hex[1], 16);
  const custom = /"Custom":\s*(\d+)/.exec(text);
  if (custom) return Number(custom[1]);
  const anchor = /Error Number: (\d+)/.exec(text);
  return anchor ? Number(anchor[1]) : undefined;
}

/**
 * The priority fee to pay (T-176): the given percentile of the recent prioritization fees of the
 * accounts a transaction writes, in micro-lamports per compute unit, at most `cap`; 0 with no samples.
 */
export function priorityFeeFrom(samples: number[], percentile = 75, cap = 100_000): number {
  const sorted = samples.filter((n) => Number.isFinite(n) && n >= 0).sort((a, b) => a - b);
  if (sorted.length === 0) return 0;
  const at = Math.min(sorted.length - 1, Math.floor((sorted.length * percentile) / 100));
  return Math.min(cap, Math.floor(sorted[at]));
}

/** The program instruction an instruction's data names (its Anchor discriminator), for the cost lines. */
let NAMES: Map<string, string> | undefined;
export function instructionName(data: Buffer | Uint8Array): string {
  NAMES ??= new Map(Object.keys(instructionsFor({ ...ALL_FEATURES, m3: true, versionBytes: true, dealV2: true } as never)).map((n) => [instructionDiscriminator(n).toString("hex"), n]));
  return NAMES.get(Buffer.from(data).subarray(0, 8).toString("hex")) ?? "unknown";
}

/** What sent transactions cost (T-176's measurement), by the instruction names they carried. */
export interface CostLine {
  transactions: number;
  computeUnits: number;
  feeLamports: number;
}

/** A real cluster through @solana/web3.js. */
export class Web3Adapter implements ChainAdapter {
  readonly programId: PublicKey;
  readonly cluster: string;
  readonly connection: Connection;
  #authority: Keypair;

  /** T-176: priority fees from recent fees when NOONFALL_PRIORITY_FEES=1, at most NOONFALL_PRIORITY_MAX micro-lamports a CU. */
  priorityFees = process.env.NOONFALL_PRIORITY_FEES === "1";
  priorityCap = Number(process.env.NOONFALL_PRIORITY_MAX ?? 100_000);
  /** T-176: each confirmed transaction's compute units and fee, read back when NOONFALL_COST_LOG=1. */
  costLog = process.env.NOONFALL_COST_LOG === "1";
  readonly costs = new Map<string, CostLine>();
  #feeCache?: { at: number; key: string; fee: number };

  constructor(options: { rpcUrl: string; programId: PublicKey; authority: Keypair; cluster?: string }) {
    this.connection = new Connection(options.rpcUrl, "confirmed");
    this.programId = options.programId;
    this.#authority = options.authority;
    this.cluster = options.cluster ?? clusterOf(options.rpcUrl);
    const mint = process.env.NOONFALL_USDC_MINT;
    this.usdcMint = mint ? new PublicKey(mint) : undefined;
  }

  readonly usdcMint?: PublicKey;

  get authority(): PublicKey {
    return this.#authority.publicKey;
  }

  async getAccount(address: PublicKey): Promise<Buffer | null> {
    const info = await this.connection.getAccountInfo(address, "confirmed");
    // An account the program does not own is not one of its accounts, whatever its address.
    return info && info.owner.equals(this.programId) ? Buffer.from(info.data) : null;
  }

  async coreAsset(address: PublicKey): Promise<{ owner: PublicKey; frozen: boolean } | null> {
    const info = await this.connection.getAccountInfo(address, "confirmed");
    if (!info) return null;
    if (!info.owner.equals(new PublicKey(CORE_PROGRAM_ID))) throw new Error("asset is not owned by Core");
    return decodeCoreAsset(Buffer.from(info.data));
  }

  async getAccounts(addresses: PublicKey[]): Promise<(Buffer | null)[]> {
    const out: (Buffer | null)[] = [];
    for (let i = 0; i < addresses.length; i += 100) {
      const infos = await this.connection.getMultipleAccountsInfo(addresses.slice(i, i + 100), "confirmed");
      for (const info of infos) out.push(info && info.owner.equals(this.programId) ? Buffer.from(info.data) : null);
    }
    return out;
  }

  async programAccounts(dataSize: number | undefined, filters: Memcmp[]): Promise<ProgramAccount[]> {
    const memcmps = filters.map((f) => ({ memcmp: { offset: f.offset, bytes: base58(f.bytes) } }));
    const found = await this.connection.getProgramAccounts(this.programId, {
      commitment: "confirmed",
      filters: dataSize === undefined ? memcmps : [{ dataSize }, ...memcmps],
    });
    return found.map((a) => ({ address: a.pubkey, data: Buffer.from(a.account.data) }));
  }

  async balance(address: PublicKey): Promise<bigint> {
    return BigInt(await this.connection.getBalance(address, "confirmed"));
  }

  async recentBlockhash(): Promise<string> {
    return (await this.connection.getLatestBlockhash("confirmed")).blockhash;
  }

  /** The priority fee for a transaction writing these accounts, cached for 20 s per account set. */
  async #priorityFee(instructions: TransactionInstruction[]): Promise<number> {
    const writable = [...new Set(instructions.flatMap((ix) => ix.keys.filter((k) => k.isWritable).map((k) => k.pubkey.toBase58())))].slice(0, 128);
    const key = writable.join(",");
    const now = Date.now();
    if (this.#feeCache && this.#feeCache.key === key && now - this.#feeCache.at < 20_000) return this.#feeCache.fee;
    const recent = await this.connection.getRecentPrioritizationFees({ lockedWritableAccounts: writable.map((k) => new PublicKey(k)) }).catch(() => []);
    const fee = priorityFeeFrom(recent.map((r) => r.prioritizationFee), 75, this.priorityCap);
    this.#feeCache = { at: now, key, fee };
    return fee;
  }

  /** The cost lines so far: transactions, compute units and fees by instruction names (T-176). */
  costReport(): Record<string, CostLine & { cuPerTransaction: number; lamportsPerTransaction: number }> {
    return Object.fromEntries([...this.costs].map(([k, c]) => [k, { ...c, cuPerTransaction: Math.round(c.computeUnits / c.transactions), lamportsPerTransaction: Math.round(c.feeLamports / c.transactions) }]));
  }

  async #recordCost(signature: string, instructions: TransactionInstruction[]): Promise<void> {
    const tx = await this.connection.getTransaction(signature, { commitment: "confirmed", maxSupportedTransactionVersion: 0 }).catch(() => null);
    if (!tx?.meta) return;
    const names = instructions.map((ix) => (ix.programId.equals(this.programId) ? instructionName(ix.data) : ix.programId.toBase58().slice(0, 8))).join("+");
    const line = this.costs.get(names) ?? { transactions: 0, computeUnits: 0, feeLamports: 0 };
    line.transactions += 1;
    line.computeUnits += tx.meta.computeUnitsConsumed ?? 0;
    line.feeLamports += tx.meta.fee;
    this.costs.set(names, line);
  }

  async sendRaw(serialized: Buffer | Uint8Array): Promise<string> {
    const { blockhash, lastValidBlockHeight } = await this.connection.getLatestBlockhash("confirmed");
    let signature: string;
    try {
      signature = await this.connection.sendRawTransaction(serialized, { preflightCommitment: "confirmed" });
    } catch (err) {
      throw new ChainTxError((err as Error).message, programErrorCode(err));
    }
    const confirmed = await this.connection.confirmTransaction({ signature, blockhash, lastValidBlockHeight }, "confirmed");
    if (confirmed.value.err) throw new ChainTxError(`transaction ${signature} failed: ${JSON.stringify(confirmed.value.err)}`, programErrorCode(confirmed.value.err));
    return signature;
  }

  async send(instructions: TransactionInstruction[], options: SendOptions = {}): Promise<string> {
    const tx = new Transaction();
    if (options.computeUnits) tx.add(ComputeBudgetProgram.setComputeUnitLimit({ units: options.computeUnits }));
    if (this.priorityFees) {
      const fee = await this.#priorityFee(instructions);
      if (fee > 0) tx.add(ComputeBudgetProgram.setComputeUnitPrice({ microLamports: fee }));
    }
    tx.add(...instructions);
    const { blockhash, lastValidBlockHeight } = await this.connection.getLatestBlockhash("confirmed");
    tx.recentBlockhash = blockhash;
    tx.feePayer = this.#authority.publicKey;
    tx.sign(this.#authority);
    let signature: string;
    try {
      signature = await this.connection.sendRawTransaction(tx.serialize(), { preflightCommitment: "confirmed" });
    } catch (err) {
      let logs: string[] = [];
      if (err instanceof SendTransactionError) logs = (await err.getLogs(this.connection).catch(() => [])) ?? [];
      throw new ChainTxError((err as Error).message, programErrorCode(err) ?? programErrorCode(logs.join("\n")), logs);
    }
    const confirmed = await this.connection.confirmTransaction({ signature, blockhash, lastValidBlockHeight }, "confirmed");
    if (confirmed.value.err) throw new ChainTxError(`transaction ${signature} failed: ${JSON.stringify(confirmed.value.err)}`, programErrorCode(confirmed.value.err));
    if (this.costLog) await this.#recordCost(signature, instructions);
    return signature;
  }

  cosign(tx: Transaction): void {
    tx.partialSign(this.#authority);
  }

  async now(): Promise<number> {
    const info = await this.connection.getAccountInfo(SYSVAR_CLOCK_PUBKEY, "confirmed");
    if (!info) return Math.floor(Date.now() / 1000);
    return Number(Buffer.from(info.data).readBigInt64LE(32));
  }

  async signatures(address: PublicKey, query: SignatureQuery = {}): Promise<SignatureInfo[]> {
    const found = await this.connection.getSignaturesForAddress(address, { before: query.before, until: query.until, limit: query.limit }, "confirmed");
    return found.map((s) => ({ signature: s.signature, slot: s.slot, failed: s.err !== null }));
  }
  async transactionEvents(signature: string): Promise<{ slot: number; blockTime: number | null; events: string[] } | null> {
    const tx = await this.connection.getTransaction(signature, { commitment: "confirmed", maxSupportedTransactionVersion: 0 });
    if (!tx) return null;
    const events = (tx.meta?.logMessages ?? []).filter((l) => l.startsWith("Program data: ")).map((l) => l.slice("Program data: ".length));
    return { slot: tx.slot, blockTime: tx.blockTime ?? null, events };
  }

}

const B58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";

/** Base58 of any byte string (the memcmp filter of getProgramAccounts takes base58). */
export function base58(bytes: Uint8Array): string {
  let zeroes = 0;
  while (zeroes < bytes.length && bytes[zeroes] === 0) zeroes++;
  const digits: number[] = [];
  for (let i = zeroes; i < bytes.length; i++) {
    let carry = bytes[i];
    for (let j = 0; j < digits.length; j++) {
      carry += digits[j] << 8;
      digits[j] = carry % 58;
      carry = (carry / 58) | 0;
    }
    while (carry > 0) {
      digits.push(carry % 58);
      carry = (carry / 58) | 0;
    }
  }
  return B58[0].repeat(zeroes) + digits.reverse().map((d) => B58[d]).join("");
}

/** Decodes base58, or undefined when the text is not base58. */
export function fromBase58(text: string): Buffer | undefined {
  let zeroes = 0;
  while (zeroes < text.length && text[zeroes] === B58[0]) zeroes++;
  const bytes: number[] = [];
  for (let i = zeroes; i < text.length; i++) {
    let carry = B58.indexOf(text[i]);
    if (carry < 0) return undefined;
    for (let j = 0; j < bytes.length; j++) {
      carry += bytes[j] * 58;
      bytes[j] = carry & 0xff;
      carry >>= 8;
    }
    while (carry > 0) {
      bytes.push(carry & 0xff);
      carry >>= 8;
    }
  }
  return Buffer.from([...new Array(zeroes).fill(0), ...bytes.reverse()]);
}

/** The cluster an RPC URL points at, by its host. */
export function clusterOf(rpcUrl: string): string {
  if (/devnet/i.test(rpcUrl)) return "devnet";
  if (/testnet/i.test(rpcUrl)) return "testnet";
  if (/localhost|127\.0\.0\.1|\[::1\]/i.test(rpcUrl)) return "localnet";
  if (/mainnet/i.test(rpcUrl)) return "mainnet";
  return "unknown";
}

/** Read the owner and freeze delegate of a Core AssetV1 account. */
export function decodeCoreAsset(data: Buffer): { owner: PublicKey; frozen: boolean } {
  if (data.length < 34 || data[0] !== 1) throw new Error("invalid Core AssetV1");
  const owner = new PublicKey(data.subarray(1, 33));
  let at = 33;
  const authority = data.readUInt8(at++);
  if (authority > 2) throw new Error("invalid Core update authority");
  if (authority) at += 32;
  for (let i = 0; i < 2; i++) {
    const length = data.readUInt32LE(at);
    at += 4 + length;
    if (at > data.length) throw new Error("invalid Core metadata");
  }
  const seq = data.readUInt8(at++);
  if (seq > 1) throw new Error("invalid Core sequence");
  if (seq) at += 8;
  if (at === data.length) return { owner, frozen: false };
  if (data.readUInt8(at) !== 3) throw new Error("invalid Core plugin header");
  const registry = Number(data.readBigUInt64LE(at + 1));
  if (!Number.isSafeInteger(registry) || data.readUInt8(registry) !== 4) throw new Error("invalid Core plugin registry");
  at = registry + 1;
  const count = data.readUInt32LE(at); at += 4;
  let frozen = false;
  for (let i = 0; i < count; i++) {
    const type = data.readUInt8(at++);
    const authorityType = data.readUInt8(at++);
    if (authorityType > 3) throw new Error("invalid Core plugin authority");
    if (authorityType === 3) at += 32;
    const offset = Number(data.readBigUInt64LE(at)); at += 8;
    if (type === 1 || type === 5) {
      if (!Number.isSafeInteger(offset) || data.readUInt8(offset) !== type) throw new Error("invalid Core freeze plugin");
      const value = data.readUInt8(offset + 1);
      if (value > 1) throw new Error("invalid Core frozen flag");
      frozen ||= value === 1;
    }
  }
  return { owner, frozen };
}
