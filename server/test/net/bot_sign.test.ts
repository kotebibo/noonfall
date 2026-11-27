// The sign-in helper for game/net/bot_client.gd: it signs the C5 text with a real ed25519
// keypair, reads a Solana-style wallet file, and never echoes the secret.

import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { Keypair } from "@solana/web3.js";
import { base58Decode, base58Encode, readWallet, signMessage, verifySignature } from "../../src/net/bot_sign.ts";

const HELPER = fileURLToPath(new URL("../../src/net/bot_sign.ts", import.meta.url));

function walletFile(): { path: string; wallet: string; keypair: Keypair } {
  const keypair = Keypair.generate();
  const dir = mkdtempSync(join(tmpdir(), "noonfall-bot-sign-"));
  const path = join(dir, "key.json");
  writeFileSync(path, JSON.stringify(Array.from(keypair.secretKey)));
  return { path, wallet: keypair.publicKey.toBase58(), keypair };
}

test("base58Encode round-trips through decode", () => {
  for (const bytes of [new Uint8Array([0, 0, 1, 2, 3]), new Uint8Array([255, 254, 253]), Keypair.generate().publicKey.toBytes()]) {
    const text = base58Encode(bytes);
    assert.deepEqual(Array.from(base58Decode(text)), Array.from(bytes));
  }
});

test("base58Encode matches @solana/web3.js", () => {
  for (let i = 0; i < 5; i++) {
    const k = Keypair.generate();
    assert.equal(base58Encode(k.publicKey.toBytes()), k.publicKey.toBase58());
  }
});

test("readWallet refuses anything but 64 bytes", () => {
  const dir = mkdtempSync(join(tmpdir(), "noonfall-bot-sign-"));
  const bad = join(dir, "bad.json");
  writeFileSync(bad, JSON.stringify([1, 2, 3]));
  assert.throws(() => readWallet(bad), /64 bytes/);
});

test("signMessage and verifySignature agree", () => {
  const { path, wallet } = walletFile();
  const key = readWallet(path);
  const message = "Noonfall sign-in\nwallet: " + wallet + "\nissued: 1700000000\nnonce: deadbeefcafebabedeadbeefcafebabe";
  const sig = base58Encode(signMessage(key.seed, message));
  assert.ok(verifySignature(wallet, message, sig));
  assert.ok(!verifySignature(wallet, message + "x", sig));
});

test("CLI prints only the wallet without a message", () => {
  const { path, wallet } = walletFile();
  const run = spawnSync("node", [HELPER, path], { encoding: "utf8" });
  assert.equal(run.status, 0, run.stderr);
  const out = JSON.parse(run.stdout.trim()) as { wallet: string; signature?: string };
  assert.equal(out.wallet, wallet);
  assert.equal(out.signature, undefined);
});

test("CLI signs a message and verifies", () => {
  const { path, wallet } = walletFile();
  const message = "Noonfall sign-in\nwallet: " + wallet + "\nissued: 1700000000\nnonce: 00112233445566778899aabbccddeeff";
  const run = spawnSync("node", [HELPER, path, message], { encoding: "utf8" });
  assert.equal(run.status, 0, run.stderr);
  const out = JSON.parse(run.stdout.trim()) as { wallet: string; signature: string };
  assert.equal(out.wallet, wallet);
  assert.ok(verifySignature(out.wallet, message, out.signature));
  // The wallet file content must not appear in stdout.
  assert.doesNotMatch(run.stdout, /\[\s*\d+\s*,/);
});

test("CLI with a missing file reports a shape error without echoing a path body", () => {
  const run = spawnSync("node", [HELPER, join(tmpdir(), "no-such-wallet.json")], { encoding: "utf8" });
  assert.notEqual(run.status, 0);
  assert.match(run.stderr, /cannot read wallet/);
  assert.doesNotMatch(run.stderr, /\[.*,.*,/);
});
