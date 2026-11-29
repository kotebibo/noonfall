// The program vectors of the parallel work amendment (P2): one JSON family per server half, each
// case a transaction against a "before" state with the accounts, events and Core summary it must
// leave. runVectorFamily replays a family's cases through fake.ts (shared by vectors.test.ts and
// the per-family tests).
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import type { TestContext } from "node:test";
import { Keypair, PublicKey, Transaction } from "@solana/web3.js";
import { isProgramError } from "../../src/chain/adapter.ts";
import { FakeChain } from "../../src/chain/fake.ts";
import { buildInstruction, instructionsFor } from "../../src/chain/instructions.ts";

export async function runVectorFamily(t: TestContext, vectors: any): Promise<void> {
  for (const row of vectors.cases) {
    await t.test(row.name, { skip: row.fakeSkip || false }, async () => {
      const keys = new Map<string, Keypair>();
      for (const name of row.keys as string[]) {
        const seed = createHash("sha256").update(`noonfall-vector:${name}`).digest();
        keys.set(name, Keypair.fromSeed(seed));
      }
      const signers = (row.signers as string[]).map((name) => {
        const signer = keys.get(name);
        assert.ok(signer, `unknown signer ${name}`);
        return signer;
      });
      assert.ok(signers.length > 0, "a transaction needs a payer");
      const programId = new PublicKey(vectors.program);
      const fake = FakeChain.fromState({
        slot: row.clock.slot,
        clock: row.clock.unixTimestamp,
        authority: Array.from((keys.get("authority") ?? signers[0]).secretKey),
        accounts: Object.entries(row.before as Record<string, { owner: string; lamports: number; data: string }>).map(([address, account]) => ({
          address,
          owner: account.owner,
          lamports: String(account.lamports),
          data: Buffer.from(account.data, "hex").toString("base64"),
        })),
        signatures: [],
        features: vectors.build,
      }, { programId });
      const defs = instructionsFor(vectors.build);
      const tx = new Transaction({ feePayer: signers[0].publicKey, recentBlockhash: await fake.recentBlockhash() });
      for (const instruction of row.tx) {
        const def = defs[instruction.ix];
        assert.ok(def, `unknown instruction ${instruction.ix}`);
        const accounts = Object.fromEntries(Object.entries(instruction.accounts as Record<string, string | null>).map(([name, value]) => [name, value ? new PublicKey(value) : undefined]));
        const args = { ...instruction.args };
        for (const field of def.args) {
          if (field.type === "pubkey") args[field.name] = new PublicKey(args[field.name]);
          if (field.type === "u64" || field.type === "i64") args[field.name] = BigInt(args[field.name]);
        }
        tx.add(buildInstruction(programId, def, accounts, args, vectors.build));
      }
      tx.sign(...signers);
      if (row.expect.error) {
        await assert.rejects(fake.sendRaw(tx.serialize()), (err: unknown) => {
          assert.ok(isProgramError(err, row.expect.error));
          assert.equal((err as { code: number }).code, row.expect.code);
          return true;
        });
        return;
      }
      await fake.sendRaw(tx.serialize());
      const after = fake.exportState().accounts;
      for (const [address, expected] of Object.entries(row.expect.after as Record<string, { lamports: number; data: string } | null>)) {
        const actual = after.find((account) => account.address === address);
        if (expected === null) {
          assert.equal(actual, undefined, address);
        } else {
          assert.ok(actual, address);
          assert.equal(actual.lamports, String(expected.lamports), address);
          assert.equal(Buffer.from(actual.data, "base64").toString("hex"), expected.data, address);
        }
      }
      for (const [address, original] of Object.entries(row.before as Record<string, { owner: string; lamports: number; data: string }>)) {
        if (address in row.expect.after) continue;
        const actual = after.find((account) => account.address === address);
        assert.ok(actual, address);
        assert.equal(actual.owner, original.owner, address);
        assert.equal(actual.lamports, String(original.lamports), address);
        assert.equal(Buffer.from(actual.data, "base64").toString("hex"), original.data, address);
      }
      // P2's Core summary: each asset the vector names, by its owner and whether it is frozen.
      for (const [address, expected] of Object.entries((row.expect.core ?? {}) as Record<string, { owner: string; frozen: boolean } | null>)) {
        const actual = fake.coreAsset(new PublicKey(address));
        if (expected === null) assert.equal(actual, null, address);
        else assert.deepEqual(actual && { owner: actual.owner.toBase58(), frozen: actual.frozen }, expected, address);
      }
      assert.deepEqual(fake.history.at(-1)?.events ?? [], row.expect.events ?? []);
    });
  }
}
