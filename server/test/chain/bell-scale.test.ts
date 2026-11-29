// The chain at Bell scale (T-176): the priority fee from recent fees (a percentile, capped), added
// to what the authority sends only when NOONFALL_PRIORITY_FEES is on, and the cost lines
// (transactions, compute units, fees by instruction) read back when the cost log is on.
import assert from "node:assert/strict";
import { test } from "node:test";
import { ComputeBudgetProgram, Keypair, Transaction } from "@solana/web3.js";
import { instructionName, priorityFeeFrom, Web3Adapter } from "../../src/chain/adapter.ts";
import { commitBellIx } from "../../src/chain/instructions.ts";

test("the priority fee: the 75th percentile of recent fees, capped, 0 with none", () => {
  assert.equal(priorityFeeFrom([]), 0);
  assert.equal(priorityFeeFrom([0, 0, 0, 0]), 0);
  assert.equal(priorityFeeFrom([10, 20, 30, 40]), 40);
  assert.equal(priorityFeeFrom([10, 20, 30, 40, 50, 60, 70, 80]), 70);
  assert.equal(priorityFeeFrom([1_000_000, 2_000_000], 75, 100_000), 100_000);
});

function mocked(priority: boolean, costLog: boolean) {
  const programId = Keypair.generate().publicKey;
  const adapter = new Web3Adapter({ rpcUrl: "http://127.0.0.1:1", programId, authority: Keypair.generate(), cluster: "localnet" });
  adapter.priorityFees = priority;
  adapter.costLog = costLog;
  const sent: Transaction[] = [];
  Object.defineProperty(adapter, "connection", {
    value: {
      getRecentPrioritizationFees: async () => [10, 20, 30, 400].map((prioritizationFee, slot) => ({ slot, prioritizationFee })),
      getLatestBlockhash: async () => ({ blockhash: "11111111111111111111111111111111", lastValidBlockHeight: 100 }),
      sendRawTransaction: async (raw: Buffer) => {
        sent.push(Transaction.from(raw));
        return "sig-" + sent.length;
      },
      confirmTransaction: async () => ({ value: { err: null } }),
      getTransaction: async () => ({ meta: { computeUnitsConsumed: 12_345, fee: 6_000 } }),
    },
  });
  return { adapter, sent, programId };
}

test("a send carries the priority fee only when it is on, and the cost log adds up by instruction", async () => {
  const off = mocked(false, false);
  await off.adapter.send([commitBellIx(off.programId, off.adapter.authority, 7, Buffer.alloc(32, 1))]);
  assert.ok(!off.sent[0].instructions.some((ix) => ix.programId.equals(ComputeBudgetProgram.programId)), "off: no compute budget instruction");
  const on = mocked(true, true);
  await on.adapter.send([commitBellIx(on.programId, on.adapter.authority, 7, Buffer.alloc(32, 1))]);
  await on.adapter.send([commitBellIx(on.programId, on.adapter.authority, 8, Buffer.alloc(32, 2))]);
  const budget = on.sent[0].instructions.find((ix) => ix.programId.equals(ComputeBudgetProgram.programId))!;
  assert.ok(budget, "on: a compute unit price is set");
  assert.equal(budget.data[0], 3, "SetComputeUnitPrice");
  assert.equal(budget.data.readBigUInt64LE(1), 400n, "the 75th percentile of 10, 20, 30, 400");
  assert.equal(instructionName(commitBellIx(on.programId, on.adapter.authority, 1, Buffer.alloc(32)).data), "commit_bell");
  assert.deepEqual(on.adapter.costReport(), { commit_bell: { transactions: 2, computeUnits: 24_690, feeLamports: 12_000, cuPerTransaction: 12_345, lamportsPerTransaction: 6_000 } });
});
