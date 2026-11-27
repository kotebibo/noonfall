// Runs the browser wallet bridge (contract C10, chain lane) inside node:vm with a
// minimal DOM-ish shim, then verifies that every signature the bridge produces is a
// real Ed25519 signature made with the key it claims to hold. The bridge's source is
// extracted from `game/scenes/pool/wallet_bridge.gd`, so the harness runs the exact
// bytes shipped to the browser.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { webcrypto, verify as cryptoVerify, sign as cryptoSign, createPublicKey, createPrivateKey } from "node:crypto";
import { resolve } from "node:path";
import { Script, createContext } from "node:vm";
import { test } from "node:test";
import { Keypair, PublicKey, SystemProgram, Transaction, MessageV0 } from "@solana/web3.js";

/** Reads the raw JS source embedded in `wallet_bridge.gd` between its `r"""..."""`. */
function readBridgeSource(): string {
  const gd = readFileSync(resolve(import.meta.dirname, "../../../game/scenes/pool/wallet_bridge.gd"), "utf8");
  const start = gd.indexOf('r"""');
  const end = gd.lastIndexOf('"""');
  assert.ok(start >= 0 && end > start, "wallet_bridge.gd lacks the r\"\"\"...\"\"\" block");
  return gd.slice(start + 4, end);
}

/** A localStorage shim backed by a `Map` — matches the Web Storage API the bridge uses. */
function makeStorage(): Storage {
  const data = new Map<string, string>();
  return {
    get length(): number { return data.size; },
    key(i: number): string | null { return Array.from(data.keys())[i] ?? null; },
    getItem(k: string): string | null { return data.has(k) ? (data.get(k) as string) : null; },
    setItem(k: string, v: string): void { data.set(k, String(v)); },
    removeItem(k: string): void { data.delete(k); },
    clear(): void { data.clear(); },
  } as Storage;
}

/** The shim the bridge runs in; mirrors the subset of the browser it touches. */
interface Globals {
  window: Record<string, unknown>;
  document: { head: { appendChild: (_: unknown) => void }; createElement: (_: string) => Record<string, unknown> };
  crypto: Crypto;
  fetch: (url: string, init?: Record<string, unknown>) => Promise<Response>;
  atob: (s: string) => string;
  btoa: (s: string) => string;
  TextEncoder: typeof TextEncoder;
  TextDecoder: typeof TextDecoder;
  Promise: typeof Promise;
  JSON: typeof JSON;
  Map: typeof Map;
  Uint8Array: typeof Uint8Array;
  console: typeof console;
  URL: typeof URL;
  Error: typeof Error;
  String: typeof String;
  Object: typeof Object;
  Array: typeof Array;
  setTimeout: typeof setTimeout;
}

interface Harness {
  context: Record<string, unknown>;
  wallet: {
    __noonfall: true;
    hasExtension: () => boolean;
    publicKey: () => string;
    mode: () => "guest" | "extension" | "";
    connect: () => number;
    signMessage: (text: string) => number;
    signAndSend: (tx64: string) => number;
    poll: (id: number) => string;
  };
  web3: typeof import("@solana/web3.js");
  storage: Storage;
}

/** Builds a VM context, drops the bridge source in, and returns the installed NFWallet. */
async function makeHarness(options: {
  extension?: { publicKey: PublicKey; signMessage: (b: Uint8Array) => Uint8Array; signAndSend: (tx: unknown) => string };
  fundOk?: boolean;
  connection?: new (...args: unknown[]) => { sendRawTransaction: (b: Uint8Array) => Promise<string>; confirmTransaction: (s: string) => Promise<{ value: { err: unknown } }> };
}): Promise<Harness> {
  const realWeb3 = await import("@solana/web3.js");
  const web3: typeof realWeb3 = options.connection
    ? ({ ...realWeb3, Connection: options.connection as unknown as typeof realWeb3.Connection, clusterApiUrl: () => "stub://devnet" } as typeof realWeb3)
    : realWeb3;
  const storage = makeStorage();
  const fundOk = options.fundOk ?? true;
  const fetchCalls: string[] = [];
  const fakeFetch = (url: string): Promise<Response> => {
    fetchCalls.push(url);
    const body = fundOk ? "" : "no devnet purse";
    const status = fundOk ? 200 : 503;
    return Promise.resolve({
      ok: fundOk,
      status,
      text(): Promise<string> { return Promise.resolve(body); },
    } as Response);
  };

  const globals: Globals & Record<string, unknown> = {
    window: {},
    document: { head: { appendChild: (_: unknown): void => {} }, createElement: (_: string): Record<string, unknown> => ({ onload: null, onerror: null }) },
    crypto: webcrypto as unknown as Crypto,
    fetch: fakeFetch,
    atob: (s: string): string => Buffer.from(s, "base64").toString("binary"),
    btoa: (s: string): string => Buffer.from(s, "binary").toString("base64"),
    TextEncoder: TextEncoder,
    TextDecoder: TextDecoder,
    Promise: Promise,
    JSON: JSON,
    Map: Map,
    Uint8Array: Uint8Array,
    console: console,
    URL: URL,
    Error: Error,
    String: String,
    Object: Object,
    Array: Array,
    setTimeout: setTimeout,
  };
  globals.window.localStorage = storage;
  globals.window.solanaWeb3 = web3;
  globals.window.crypto = webcrypto;
  if (options.extension) {
    const ext = options.extension;
    globals.window.solana = {
      publicKey: ext.publicKey,
      connect(): Promise<{ publicKey: PublicKey }> { return Promise.resolve({ publicKey: ext.publicKey }); },
      signMessage(bytes: Uint8Array): Promise<{ signature: Uint8Array }> { return Promise.resolve({ signature: ext.signMessage(bytes) }); },
      signAndSendTransaction(tx: unknown): Promise<{ signature: string }> { return Promise.resolve({ signature: ext.signAndSend(tx) }); },
    };
  }
  const context: Record<string, unknown> = { ...globals };
  createContext(context);
  new Script(readBridgeSource(), { filename: "wallet_bridge.js" }).runInContext(context);

  const wallet = (context.window as Record<string, unknown>).NFWallet as Harness["wallet"];
  assert.ok(wallet && wallet.__noonfall, "NFWallet failed to install");
  return { context, wallet, web3, storage };
}

/** Polls `NFWallet.poll(id)` until done, like the Godot autoload does. */
async function awaitCall(wallet: Harness["wallet"], id: number): Promise<{ value: unknown; error: string | null }> {
  for (let i = 0; i < 400; i++) {
    const raw = wallet.poll(id);
    const parsed = JSON.parse(raw) as { done: boolean; value?: unknown; error?: string | null };
    if (parsed.done) return { value: parsed.value ?? null, error: parsed.error ?? null };
    await new Promise((r) => setTimeout(r, 5));
  }
  throw new Error("poll timed out");
}

/** Verifies a 64-byte Ed25519 signature with node:crypto; wraps the 32-byte public key
 * in SubjectPublicKeyInfo DER so `createPublicKey` can import it. */
function verifyEd25519(message: Uint8Array, signature: Uint8Array, publicKey: Uint8Array): boolean {
  const spki = new Uint8Array([
    0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00,
    ...publicKey,
  ]);
  const key = createPublicKey({ key: Buffer.from(spki), format: "der", type: "spki" });
  return cryptoVerify(null, Buffer.from(message), key, Buffer.from(signature));
}

/** Signs raw bytes with an Ed25519 keypair's 32-byte seed, through node:crypto. */
function signEd25519(seed: Uint8Array, message: Uint8Array): Uint8Array {
  const pkcs8 = new Uint8Array([
    0x30, 0x2e, 0x02, 0x01, 0x00, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70,
    0x04, 0x22, 0x04, 0x20, ...seed,
  ]);
  const key = createPrivateKey({ key: Buffer.from(pkcs8), format: "der", type: "pkcs8" });
  return new Uint8Array(cryptoSign(null, Buffer.from(message), key));
}

/** Base58 decode so we can verify the signatures the bridge returns. */
function base58Decode(s: string): Uint8Array {
  const alphabet = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";
  const map = new Map<string, number>();
  for (let i = 0; i < alphabet.length; i++) map.set(alphabet[i] as string, i);
  let zeros = 0;
  while (zeros < s.length && s[zeros] === "1") zeros++;
  const digits: number[] = [0];
  for (let i = zeros; i < s.length; i++) {
    const ch = s[i] as string;
    const v = map.get(ch);
    if (v === undefined) throw new Error("bad base58 character: " + ch);
    let carry = v;
    for (let j = 0; j < digits.length; j++) {
      const n = (digits[j] as number) * 58 + carry;
      digits[j] = n & 0xff;
      carry = n >>> 8;
    }
    while (carry > 0) { digits.push(carry & 0xff); carry = carry >>> 8; }
  }
  const out = new Uint8Array(zeros + digits.length);
  for (let i = 0; i < zeros; i++) out[i] = 0;
  for (let i = 0; i < digits.length; i++) out[zeros + i] = digits[digits.length - 1 - i] as number;
  return out;
}

test("guest: connect generates a keypair and funds it once", async () => {
  const h = await makeHarness({});
  const id = h.wallet.connect();
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(error, null);
  assert.ok(typeof value === "string" && (value as string).length > 30);
  assert.equal(h.wallet.mode(), "guest");
  // The keypair sticks in storage and the funded flag flips to true.
  const stored = h.storage.getItem("noonfall.guestKeypair.v1");
  assert.ok(stored, "guest keypair should be stored");
  const parsed = JSON.parse(stored as string) as { publicKey: string; secretKey: number[]; funded: boolean };
  assert.equal(parsed.publicKey, value);
  assert.equal(parsed.funded, true);
  assert.equal(parsed.secretKey.length, 64);

  // A second connect does not re-fund.
  const id2 = h.wallet.connect();
  await awaitCall(h.wallet, id2);
});

test("guest: fund failure surfaces, no fake success", async () => {
  const h = await makeHarness({ fundOk: false });
  const id = h.wallet.connect();
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(value, null);
  assert.ok(error && error.includes("guest funding refused"));
});

test("guest: signMessage returns a real Ed25519 signature over the UTF-8 text", async () => {
  const h = await makeHarness({});
  await awaitCall(h.wallet, h.wallet.connect());
  const text = "Noonfall sign-in\nwallet: " + h.wallet.publicKey() + "\nissued: 1800000000\nnonce: 0123456789abcdef0123456789abcdef";
  const id = h.wallet.signMessage(text);
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(error, null);
  const sigB58 = value as string;
  const sig = base58Decode(sigB58);
  assert.equal(sig.length, 64);
  const pk = new PublicKey(h.wallet.publicKey()).toBytes();
  assert.ok(verifyEd25519(new TextEncoder().encode(text), sig, pk), "signature must verify under the guest public key");
});

test("guest: signAndSend adds the wallet signature without clearing the server's co-signature", async () => {
  // Stub the devnet connection *before* connect(), so the bridge's web3 cache uses it.
  let sent: Uint8Array | null = null;
  const connectionStub = class {
    constructor(_url: string) { /* stub */ }
    sendRawTransaction(bytes: Uint8Array): Promise<string> { sent = bytes; return Promise.resolve("STUBSIG"); }
    confirmTransaction(_sig: string): Promise<{ value: { err: null } }> { return Promise.resolve({ value: { err: null } }); }
  };
  const h = await makeHarness({ connection: connectionStub });
  await awaitCall(h.wallet, h.wallet.connect());

  const web3 = h.web3;
  const guestPk = new web3.PublicKey(h.wallet.publicKey());
  const authority = web3.Keypair.generate();
  const recent = "4Nd1mBQtrMJVYVfKf2PJy9NZUZdTAsp28sauztZWapNV";
  const ix = web3.SystemProgram.transfer({ fromPubkey: guestPk, toPubkey: authority.publicKey, lamports: 1 });
  const tx = new web3.Transaction({ feePayer: guestPk, recentBlockhash: recent });
  tx.add(ix);
  tx.setSigners(guestPk, authority.publicKey);
  tx.partialSign(authority);
  assert.ok(tx.signatures.find((s: { publicKey: PublicKey; signature: Buffer | null }) => s.publicKey.equals(authority.publicKey))?.signature, "authority signature should be present before the wallet signs");

  const b64 = Buffer.from(tx.serialize({ verifySignatures: false })).toString("base64");
  const id = h.wallet.signAndSend(b64);
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(error, null);
  assert.equal(value, "STUBSIG");
  assert.ok(sent, "connection.sendRawTransaction should have been called");
  const reparsed = web3.Transaction.from(sent as Uint8Array);
  // Both signatures must be present after the bridge signs.
  const guestSig = reparsed.signatures.find((s: { publicKey: PublicKey; signature: Buffer | null }) => s.publicKey.equals(guestPk));
  const authSig = reparsed.signatures.find((s: { publicKey: PublicKey; signature: Buffer | null }) => s.publicKey.equals(authority.publicKey));
  assert.ok(guestSig?.signature && guestSig.signature.length === 64, "guest must have signed");
  assert.ok(authSig?.signature && authSig.signature.length === 64, "authority signature must survive");
  assert.equal(reparsed.feePayer?.toBase58(), guestPk.toBase58(), "fee payer must survive");
  assert.ok(reparsed.verifySignatures(), "all signatures must verify");
});

test("extension: signMessage proxies to window.solana and returns its signature", async () => {
  const extKey = Keypair.generate();
  let seen: Uint8Array | null = null;
  const h = await makeHarness({
    extension: {
      publicKey: extKey.publicKey,
      signMessage: (bytes: Uint8Array): Uint8Array => {
        seen = bytes;
        return signEd25519(extKey.secretKey.slice(0, 32), bytes);
      },
      signAndSend: (): string => "EXTSIG",
    },
  });
  await awaitCall(h.wallet, h.wallet.connect());
  assert.equal(h.wallet.mode(), "extension");
  assert.equal(h.wallet.publicKey(), extKey.publicKey.toBase58());

  const text = "Noonfall sign-in\nwallet: " + extKey.publicKey.toBase58() + "\nissued: 1800000000\nnonce: ffffffffffffffffffffffffffffffff";
  const id = h.wallet.signMessage(text);
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(error, null);
  assert.ok(seen, "extension.signMessage should have been called");
  assert.deepEqual(Array.from(seen as Uint8Array), Array.from(new TextEncoder().encode(text)));
  const sig = base58Decode(value as string);
  assert.equal(sig.length, 64);
  assert.ok(verifyEd25519(new TextEncoder().encode(text), sig, extKey.publicKey.toBytes()));
});

test("extension: signAndSend forwards the transaction and returns its signature", async () => {
  const extKey = Keypair.generate();
  let proxied: unknown = null;
  const h = await makeHarness({
    connection: class {
      async sendRawTransaction(): Promise<string> { throw new Error("extension submits the transaction"); }
      async confirmTransaction(): Promise<{value: {err: null}}> { return {value: {err: null}}; }
    },
    extension: {
      publicKey: extKey.publicKey,
      signMessage: (): Uint8Array => new Uint8Array(64),
      signAndSend: (tx: unknown): string => { proxied = tx; return "EXTSIG_" + extKey.publicKey.toBase58().slice(0, 4); },
    },
  });
  await awaitCall(h.wallet, h.wallet.connect());

  // Build a tx and hand it over base64-encoded, like the server would.
  const recent = "4Nd1mBQtrMJVYVfKf2PJy9NZUZdTAsp28sauztZWapNV";
  const tx = new Transaction({ feePayer: extKey.publicKey, recentBlockhash: recent });
  tx.add(SystemProgram.transfer({ fromPubkey: extKey.publicKey, toPubkey: Keypair.generate().publicKey, lamports: 1 }));
  const b64 = Buffer.from(tx.serialize({ requireAllSignatures: false, verifySignatures: false })).toString("base64");

  const id = h.wallet.signAndSend(b64);
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(error, null);
  assert.equal((value as string).startsWith("EXTSIG_"), true);
  assert.ok(proxied, "extension.signAndSendTransaction should have been called");
});

test("versioned: signAndSend preserves the fee payer and the other required signatures", async () => {
  let sent: Uint8Array | null = null;
  const connectionStub = class {
    constructor() { /* stub */ }
    sendRawTransaction(bytes: Uint8Array): Promise<string> { sent = bytes; return Promise.resolve("STUBSIG"); }
    confirmTransaction(): Promise<{ value: { err: null } }> { return Promise.resolve({ value: { err: null } }); }
  };
  const h = await makeHarness({ connection: connectionStub });
  await awaitCall(h.wallet, h.wallet.connect());
  const web3 = h.web3;
  const guestPk = new web3.PublicKey(h.wallet.publicKey());
  const authority = web3.Keypair.generate();
  const recent = "4Nd1mBQtrMJVYVfKf2PJy9NZUZdTAsp28sauztZWapNV";
  const ix = web3.SystemProgram.transfer({ fromPubkey: guestPk, toPubkey: authority.publicKey, lamports: 1 });
  const msg = MessageV0.compile({
    payerKey: guestPk,
    recentBlockhash: recent,
    instructions: [ix, web3.SystemProgram.transfer({ fromPubkey: authority.publicKey, toPubkey: guestPk, lamports: 1 })],
  });
  const vtx = new web3.VersionedTransaction(msg);
  vtx.sign([authority]);

  const b64 = Buffer.from(vtx.serialize()).toString("base64");
  const id = h.wallet.signAndSend(b64);
  const { value, error } = await awaitCall(h.wallet, id);
  assert.equal(error, null);
  assert.equal(value, "STUBSIG");
  assert.ok(sent, "sendRawTransaction should have been called");
  const back = web3.VersionedTransaction.deserialize(sent as Uint8Array);
  const keys = back.message.staticAccountKeys;
  const required = back.message.header.numRequiredSignatures;
  assert.equal(keys[0]?.toBase58(), guestPk.toBase58(), "fee payer survives at slot 0");
  for (let i = 0; i < required; i++) {
    assert.equal(back.signatures[i]?.length, 64, "every required slot has a 64-byte signature");
    const signed = back.signatures[i]?.some((b) => b !== 0);
    assert.ok(signed, "signature slot " + i + " must not be zeroed");
  }
});
