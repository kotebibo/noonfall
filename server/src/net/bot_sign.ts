// Signs the C5 sign-in text for a headless bot (game/net/bot_client.gd). The bot has no ed25519
// in GDScript; it spawns this helper instead. Reading the keypair happens here only, in a
// separate process that never passes the secret back out: stdout is base58 public key and, with
// a message, its ed25519 signature. The wallet path is the only argv the bot forwards.
//
//   node server/src/net/bot_sign.ts <wallet-file> [message]
//
// The wallet file is a JSON array of 64 unsigned bytes (the Solana convention: 32-byte seed
// followed by the 32-byte public key). With no message, only the public key is printed.

import { createPrivateKey, createPublicKey, sign, verify } from "node:crypto";
import { readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

/** PKCS8 header for a 32-byte Ed25519 seed. */
const PKCS8_PREFIX = Buffer.from("302e020100300506032b657004220420", "hex");
/** SPKI header for a 32-byte Ed25519 public key. */
const SPKI_PREFIX = Buffer.from("302a300506032b6570032100", "hex");

const B58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";

export function base58Encode(bytes: Uint8Array): string {
  let zeroes = 0;
  while (zeroes < bytes.length && bytes[zeroes] === 0) zeroes++;
  // Convert to base58 via big-integer arithmetic on bytes.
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
  let out = "";
  for (let i = 0; i < zeroes; i++) out += B58[0];
  for (let i = digits.length - 1; i >= 0; i--) out += B58[digits[i]];
  return out;
}

export interface Keypair {
  seed: Uint8Array;
  publicKey: Uint8Array;
}

/** Reads a Solana-style wallet file. The 64-byte array is seed || public key. */
export function readWallet(path: string): Keypair {
  const parsed = JSON.parse(readFileSync(path, "utf8")) as unknown;
  if (!Array.isArray(parsed) || parsed.length !== 64) throw new Error("wallet file must be a JSON array of 64 bytes");
  for (const b of parsed) if (typeof b !== "number" || b < 0 || b > 255 || !Number.isInteger(b)) throw new Error("wallet file must be a JSON array of 64 bytes");
  const bytes = Uint8Array.from(parsed as number[]);
  return { seed: bytes.slice(0, 32), publicKey: bytes.slice(32) };
}

export function signMessage(seed: Uint8Array, message: string): Uint8Array {
  const key = createPrivateKey({ key: Buffer.concat([PKCS8_PREFIX, Buffer.from(seed)]), format: "der", type: "pkcs8" });
  return sign(null, Buffer.from(message, "utf8"), key);
}

/** Verifies a base58 signature over `message` for a base58 public key. Returns true when it checks. */
export function verifySignature(publicKeyBase58: string, message: string, signatureBase58: string): boolean {
  const pub = base58Decode(publicKeyBase58);
  const sig = base58Decode(signatureBase58);
  if (pub.length !== 32 || sig.length !== 64) return false;
  const key = createPublicKey({ key: Buffer.concat([SPKI_PREFIX, Buffer.from(pub)]), format: "der", type: "spki" });
  return verify(null, Buffer.from(message, "utf8"), key, sig);
}

export function base58Decode(text: string): Uint8Array {
  if (text.length === 0) return new Uint8Array();
  let zeroes = 0;
  while (zeroes < text.length && text[zeroes] === B58[0]) zeroes++;
  const bytes: number[] = [];
  for (let i = zeroes; i < text.length; i++) {
    const v = B58.indexOf(text[i]);
    if (v < 0) throw new Error("not base58");
    let carry = v;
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
  const out = new Uint8Array(zeroes + bytes.length);
  for (let i = bytes.length - 1, j = zeroes; i >= 0; i--, j++) out[j] = bytes[i];
  return out;
}

/** Entry point: prints `{wallet, signature?}` and exits. Errors go to stderr without echoing the key. */
function main(): number {
  const args = process.argv.slice(2);
  if (args.length < 1 || args.length > 2) {
    process.stderr.write("usage: node bot_sign.ts <wallet-file> [message]\n");
    return 2;
  }
  const [walletPath, message] = args;
  let keypair: Keypair;
  try {
    keypair = readWallet(walletPath);
  } catch (err) {
    // Redact the file content; only the shape error is reported.
    process.stderr.write(`cannot read wallet: ${(err as Error).message}\n`);
    return 1;
  }
  const wallet = base58Encode(keypair.publicKey);
  if (message === undefined) {
    process.stdout.write(JSON.stringify({ wallet }) + "\n");
    return 0;
  }
  const signature = base58Encode(signMessage(keypair.seed, message));
  process.stdout.write(JSON.stringify({ wallet, signature }) + "\n");
  // Zero the seed as we leave. Node does not guarantee it, but we do not keep a reference.
  keypair.seed.fill(0);
  return 0;
}

// Only run when invoked directly; the helpers above are exported for tests.
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exitCode = main();
}
