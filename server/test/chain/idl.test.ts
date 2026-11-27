// Holds the server's declarations of the program (server/src/chain/layout.ts and
// instructions.ts) against the program's own IDL, target/idl/noonfall.json, which the chain lane
// commits with every program change. A mismatch here is a transaction the program would refuse,
// or an account the server would misread.
//
// Parts of contract C6 that the program does not have yet (instructions still being written,
// fields T-034 adds) are skipped with the reason, not failed; once the IDL has them, they bind.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { INSTRUCTIONS } from "../../src/chain/instructions.ts";
import { TYPES, accountDiscriminator, instructionDiscriminator, type BorshType } from "../../src/chain/layout.ts";

interface IdlAccount { name: string; writable?: boolean; signer?: boolean; optional?: boolean }
interface IdlInstruction { name: string; discriminator: number[]; accounts: IdlAccount[]; args: { name: string; type: unknown }[] }
interface IdlType { name: string; type: { kind: string; fields?: { name: string; type: unknown }[] } }
const idl = JSON.parse(readFileSync(new URL("../../../target/idl/noonfall.json", import.meta.url), "utf8")) as {
  address: string;
  instructions: IdlInstruction[];
  accounts: { name: string; discriminator: number[] }[];
  types: IdlType[];
};

/** The IDL's spelling of a type, in the server's (`{defined: {name}}` becomes `{defined: name}`). */
function normal(type: unknown): BorshType {
  if (typeof type === "string") return type as BorshType;
  const t = type as Record<string, unknown>;
  if ("defined" in t) return { defined: typeof t.defined === "string" ? t.defined : (t.defined as { name: string }).name };
  if ("array" in t) {
    const [inner, n] = t.array as [unknown, number];
    return { array: [normal(inner), n] };
  }
  if ("vec" in t) return { vec: normal(t.vec) };
  if ("option" in t) return { option: normal(t.option) };
  throw new Error(`unknown IDL type ${JSON.stringify(type)}`);
}

/** Fields the contract adds that the program has not shipped yet (T-034), by struct. */
const PENDING_FIELDS: Record<string, string[]> = {
  PartyEntry: ["characters"],
  Membership: ["character"],
  ClearParams: ["descent_id"],
};

for (const def of Object.values(INSTRUCTIONS)) {
  const found = idl.instructions.find((i) => i.name === def.name);
  test(`instruction ${def.name} matches the IDL`, { skip: found ? false : "not in target/idl/noonfall.json yet" }, () => {
    assert.deepEqual([...instructionDiscriminator(def.name)], found!.discriminator, "discriminator");
    const theirs = found!.accounts.map((a) => ({ name: a.name, writable: !!a.writable, signer: !!a.signer, optional: !!a.optional }));
    const pendingCharacter = (def.name === "enter_party" || def.name === "join_party") && !theirs.some((a) => a.name === "character");
    const ours = def.accounts.filter((a) => !(pendingCharacter && a.name === "character")).map((a) => ({ name: a.name, writable: a.writable, signer: a.signer, optional: !!a.optional }));
    assert.deepEqual(ours, theirs, "accounts, in order, with their flags");
    assert.deepEqual(def.args.map((a) => ({ name: a.name, type: a.type })), found!.args.map((a) => ({ name: a.name, type: normal(a.type) })), "arguments");
  });
}

for (const [name, fields] of Object.entries(TYPES)) {
  const found = idl.types.find((t) => t.name === name);
  test(`type ${name} matches the IDL`, { skip: found ? false : "not in target/idl/noonfall.json yet" }, (t) => {
    assert.equal(found!.type.kind, "struct");
    const theirs = found!.type.fields!.map((f) => ({ name: f.name, type: normal(f.type) }));
    const missing = (PENDING_FIELDS[name] ?? []).filter((f) => !theirs.some((x) => x.name === f));
    if (missing.length > 0) t.diagnostic(`${name}: ${missing.join(", ")} still to come from the program (T-034)`);
    const ours = fields.filter((f) => !missing.includes(f.name));
    assert.deepEqual(ours, theirs, "fields, in order, with their types");
  });
}

test("account discriminators are Anchor's", () => {
  for (const account of idl.accounts) assert.deepEqual([...accountDiscriminator(account.name)], account.discriminator, account.name);
});
