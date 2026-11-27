// A wallet for local play on a desktop build, where the browser bridge (wallet_bridge.gd) does not
// exist: a Solana keypair file on this machine, used by game/autoload/wallet.gd through this
// helper, the way the headless bot uses server/src/net/bot_sign.ts. The secret stays in this
// short-lived process; stdout carries only the public key, a signature or a signed transaction.
//
//   node server/src/chain/dev_wallet.ts <wallet-file> pubkey                 {"wallet"}  (creates the file if missing)
//   node server/src/chain/dev_wallet.ts <wallet-file> sign-message <hex>     {"wallet", "signature"}  (base58)
//   node server/src/chain/dev_wallet.ts <wallet-file> sign-tx <base64>       {"wallet", "transaction"}  (base64, our signature added)
//
// The wallet file is a JSON array of 64 bytes (the Solana CLI's format). Local play only: it is
// never a way to hold real funds, and no keypair file belongs in the repository.

import { createPrivateKey, sign } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { Keypair, Transaction, VersionedTransaction } from "@solana/web3.js";
import { base58 } from "./adapter.ts";
import { readKeypair } from "./env.ts";

const PKCS8_PREFIX = Buffer.from("302e020100300506032b657004220420", "hex");

/** The keypair in `file`, made (and written) when the file does not exist yet. */
export function loadOrCreate(file: string): Keypair {
  if (existsSync(file)) return readKeypair(readFileSync(file, "utf8"));
  const kp = Keypair.generate();
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, JSON.stringify(Array.from(kp.secretKey)), { mode: 0o600 });
  return kp;
}

/** Ed25519 over the bytes, base58 (what POST /api/session takes). */
export function signBytes(kp: Keypair, bytes: Uint8Array): string {
  const key = createPrivateKey({ key: Buffer.concat([PKCS8_PREFIX, Buffer.from(kp.secretKey.slice(0, 32))]), format: "der", type: "pkcs8" });
  return base58(sign(null, Buffer.from(bytes), key));
}

/** Adds our signature to a transaction the server built (other signatures are kept). */
export function signTransaction(kp: Keypair, base64: string): string {
  const bytes = Buffer.from(base64, "base64");
  try {
    const tx = Transaction.from(bytes);
    tx.partialSign(kp);
    return tx.serialize({ requireAllSignatures: false, verifySignatures: false }).toString("base64");
  } catch {
    const tx = VersionedTransaction.deserialize(bytes);
    tx.sign([kp]);
    return Buffer.from(tx.serialize()).toString("base64");
  }
}

if (import.meta.main) {
  const [file, command, arg] = process.argv.slice(2);
  try {
    if (!file || !command) throw new Error("usage: dev_wallet.ts <wallet-file> pubkey | sign-message <hex> | sign-tx <base64>");
    const kp = loadOrCreate(file);
    const wallet = kp.publicKey.toBase58();
    if (command === "pubkey") console.log(JSON.stringify({ wallet }));
    else if (command === "sign-message") console.log(JSON.stringify({ wallet, signature: signBytes(kp, Buffer.from(arg ?? "", "hex")) }));
    else if (command === "sign-tx") console.log(JSON.stringify({ wallet, transaction: signTransaction(kp, arg ?? "") }));
    else throw new Error(`unknown command ${command}`);
  } catch (err) {
    console.log(JSON.stringify({ error: (err as Error).message }));
    process.exit(1);
  }
}
